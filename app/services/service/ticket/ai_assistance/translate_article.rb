# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Service::Ticket::AIAssistance::TranslateArticle < Service::Base
  requires_current_user!

  # Guards against a spammable, directly billed provider endpoint. The per
  # article + locale deduplication is handled by the background job lock, this
  # limit only caps how many distinct translations a single agent may trigger.
  THROTTLE_LIMIT  = 20
  THROTTLE_PERIOD = 1.minute

  # Below this amount of translatable characters an article carries no useful
  # text (e.g. a bare signature or a single emoji).
  MINIMUM_TRANSLATABLE_LENGTH = 2

  class ThrottleLimitExceeded < Exceptions::Forbidden; end

  attr_reader :article, :locale, :persistence_strategy

  # @param persistence_strategy [Symbol, NilClass] @see AI::Service#initialize
  def initialize(article:, locale: nil, persistence_strategy: :stored_or_request)
    @article              = article
    @locale               = locale
    @persistence_strategy = persistence_strategy
  end

  def execute
    Service::CheckFeatureEnabled.execute(name: 'ai_assistance_article_translation')
    Service::CheckFeatureEnabled.execute(name: 'ai_provider', custom_error_message: __('AI provider is not configured.'))

    ensure_authorized!

    return if !translatable?

    # Only a fresh request may hit the provider, so a cache lookup is never throttled.
    ensure_within_throttle! if persistence_strategy != :stored_only

    AI::Service::ArticleTranslate.new(
      current_user:,
      locale:,
      context_data:         { article: },
      persistence_strategy:,
    ).execute
  end

  private

  # Translation must never bypass ticket permissions. Agent read access is
  # required explicitly, because Ticket::ArticlePolicy#show? is also true for
  # the customer of the ticket, while this is an agent only feature.
  def ensure_authorized!
    return if ::TicketPolicy.new(current_user, article.ticket).agent_read_access? &&
              ::Ticket::ArticlePolicy.new(current_user, article).show?

    raise Exceptions::Forbidden, __('You are not authorized to access this article.')
  end

  def translatable?
    article.body_as_text.to_s.strip.length >= MINIMUM_TRANSLATABLE_LENGTH
  end

  def ensure_within_throttle!
    period_identifier, lapsed_time = Time.now.to_i.divmod(THROTTLE_PERIOD.to_i)

    key       = throttle_cache_key(period_identifier)
    new_value = (Rails.cache.read(key) || 0) + 1

    Rails.cache.write(key, new_value, expires_in: THROTTLE_PERIOD.to_i - lapsed_time + 1.minute)

    return if new_value <= THROTTLE_LIMIT

    raise ThrottleLimitExceeded, __('The request limit for this operation was exceeded.')
  end

  def throttle_cache_key(period_identifier)
    [
      self.class.name,
      current_user.id,
      period_identifier,
    ].join('::')
  end
end
