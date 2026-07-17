# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Gql::Types::Ticket::AIAssistance
  class ArticleTranslationType < Gql::Types::BaseObject
    description 'The translation of a single ticket article'

    field :content, String, null: false, description: 'The sanitized translated content'
    field :content_type, String, null: false, description: 'Content type of the translated content, e.g. "text/html"'
    field :source_language, String, null: true, description: 'ISO 639-1 code of the detected source language'
    field :target_locale, String, null: false, description: 'The locale the content was translated into, e.g. "de-de"'
  end
end
