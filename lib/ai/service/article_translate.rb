# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Translates a single ticket article into a target locale.
#
# The result is persisted via AI::StoredResult, keyed by article + target locale.
# It is invalidated automatically as soon as the source body changes, because
# the stored version is a digest of the source body.
class AI::Service::ArticleTranslate < AI::Service
  IDENTIFIER = 'article_translate'.freeze

  # Elements whose text content must never be translated or altered.
  NON_TRANSLATABLE_SELECTOR = 'code, pre, kbd, samp, var, img, .notranslate'.freeze

  # Matches placeholder tokens like ⟦Z:0⟧. Deliberately uses characters which do
  # not occur in natural language and which the provider has no reason to translate.
  PLACEHOLDER_FORMAT  = '⟦Z:%<index>d⟧'.freeze
  PLACEHOLDER_PATTERN = %r{⟦Z:(\d+)⟧}

  # Bare URLs, e-mail addresses and absolute filesystem paths inside text nodes.
  PROTECTED_TEXT_PATTERN = %r{
    (?: [a-z][a-z0-9+.-]* :// [^\s<>"']+ )      # scheme://host/path
    | (?: [^\s<>"'@]+ @ [^\s<>"'@]+ \.[a-z]{2,} ) # e-mail address
    | (?: (?:^|\s) / [^\s<>"']{2,} )            # /absolute/path
  }xi

  def self.lookup_attributes(context_data, locale)
    {
      identifier:     IDENTIFIER,
      locale:,
      related_object: context_data[:article],
    }
  end

  # The stored version is a digest of the source body, so any change to the
  # article body invalidates the cached translation.
  def self.lookup_version(context_data, _locale)
    Digest::SHA256.hexdigest(context_data[:article].body.to_s)
  end

  def persistable?
    true
  end

  def analytics?
    true
  end

  def validate_result!(result)
    raise InvalidResultKeysError if !result.is_a?(Hash)
    raise InvalidResultKeysError if !result.key?('content')
  end

  private

  # The provider only ever sees the protected source, never the raw article.
  def prompt_user_content
    @prompt_user_content ||= protector.protected_content
  end

  def protector
    @protector ||= Protector.new(source_content, html: html?)
  end

  def source_content
    @source_content ||= html? ? article.body_as_html : article.body_as_text
  end

  def article
    context_data[:article]
  end

  def html?
    article.content_type.to_s.match?(%r{text/html}i)
  end

  # Provider generated markup is never trusted: placeholders are restored from
  # the original source and the result is sanitized before it is stored.
  def post_transform_result(result)
    content = protector.restore(result['content'].to_s)
    content = HtmlSanitizer.strict(content, true) if html?

    {
      'content'         => content,
      'content_type'    => html? ? 'text/html' : 'text/plain',
      'source_language' => normalized_source_language(result['source_language']),
      'target_locale'   => locale.locale,
    }
  end

  def normalized_source_language(value)
    value.to_s.strip.downcase.split(%r{[-_]}).first.presence
  end

  def options
    {
      temperature: 0.1,
    }
  end

  # Replaces content which must survive translation byte for byte with opaque
  # placeholders, and restores it afterwards.
  #
  # This protects two classes of content:
  #   * whole elements (code, pre, img, .notranslate ...)
  #   * bare URLs / e-mail addresses / paths inside otherwise translatable text
  class Protector
    attr_reader :values

    def initialize(content, html:)
      @content = content.to_s
      @html    = html
      @values  = []
    end

    def protected_content
      @protected_content ||= @html ? protect_html : protect_text(@content)
    end

    def restore(translated)
      translated.to_s.gsub(PLACEHOLDER_PATTERN) do
        index = Regexp.last_match(1).to_i
        @values[index] || ''
      end
    end

    private

    def protect_html
      fragment = Nokogiri::HTML5.fragment(@content)

      fragment.css(NON_TRANSLATABLE_SELECTOR).each do |node|
        node.replace(Nokogiri::XML::Text.new(placeholder_for(node.to_html), fragment.document))
      end

      fragment.xpath('.//text()').each do |node|
        protected_text = protect_text(node.content)
        next if protected_text == node.content

        node.content = protected_text
      end

      fragment.to_html
    end

    def protect_text(text)
      text.gsub(PROTECTED_TEXT_PATTERN) do |match|
        # Keep leading whitespace of the path branch outside of the placeholder.
        leading = match[%r{\A\s+}].to_s
        "#{leading}#{placeholder_for(match[leading.length..])}"
      end
    end

    def placeholder_for(value)
      @values << value
      format(PLACEHOLDER_FORMAT, index: @values.length - 1)
    end
  end
end
