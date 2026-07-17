# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Gql::Mutations
  class Ticket::AIAssistance::TranslateArticle < BaseMutation
    description 'Return the stored article translation or trigger its generation in the background'

    argument :article_id, GraphQL::Types::ID, loads: Gql::Types::Ticket::ArticleType, loads_pundit_method: :show?, description: 'The article to translate'

    field :translation, Gql::Types::Ticket::AIAssistance::ArticleTranslationType, description: 'The translated article, if it is already available'

    requires_permission 'ticket.agent'

    requires_enabled_setting 'ai_provider'
    requires_enabled_setting 'ai_assistance_article_translation'

    def resolve(article:)
      locale = context.current_user.locale || Locale.default

      ai_result = Service::Ticket::AIAssistance::TranslateArticle
        .with_current_user(context.current_user)
        .execute(
          article:,
          locale:,
          persistence_strategy: :stored_only,
        )

      return { translation: ai_result.content } if ai_result&.content.present?

      TicketAIAssistanceTranslateArticleJob.perform_later(article, locale, context.current_user)

      { translation: nil }
    end
  end
end
