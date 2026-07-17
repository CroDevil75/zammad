# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Gql::Subscriptions
  class Ticket::AIAssistance::ArticleTranslationUpdates < BaseSubscription

    description 'Updates to a triggered AI assistance article translation'

    argument :article_id, GraphQL::Types::ID, loads: Gql::Types::Ticket::ArticleType, loads_pundit_method: :show?, description: 'Article identifier'
    argument :locale, String, description: 'The locale to translate into, e.g. "de-de".'

    field :translation, Gql::Types::Ticket::AIAssistance::ArticleTranslationType, description: 'The translated article'
    field :error, Gql::Types::AsyncExecutionErrorType, description: 'Error that occurred during the execution of the async job'

    requires_permission 'ticket.agent'

    requires_enabled_setting 'ai_provider'
    requires_enabled_setting 'ai_assistance_article_translation'

    def update(article:, locale:) # rubocop:disable Lint/UnusedMethodArgument
      return { error: object[:error] } if object[:error]

      { translation: object[:translation] }
    end
  end
end
