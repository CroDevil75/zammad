# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class TicketAIAssistanceTranslateArticleJob < AIJob
  include HasActiveJobLock

  # Deduplicates concurrent requests for the same article, target locale and
  # source body version.
  def lock_key
    article = arguments[0]
    locale  = arguments[1]

    "#{self.class.name}/#{article.id}/#{locale}/#{AI::Service::ArticleTranslate.lookup_version({ article: }, locale)}"
  end

  def perform(article, locale, user)
    ai_result = Service::Ticket::AIAssistance::TranslateArticle
      .with_current_user(user)
      .execute(article:, locale:)

    trigger_subscription(article:, locale:, data: {
                           translation: ai_result&.content || {},
                         })
  rescue => e
    Rails.logger.error "TicketAIAssistanceTranslateArticleJob failed for article #{article.id}: #{e.message}\n#{e.backtrace.join("\n")}"

    trigger_subscription(article:, locale:, data: {
                           error: {
                             message:   e.message,
                             exception: e.class.name,
                           },
                         })
  end

  private

  def trigger_subscription(article:, locale:, data:)
    Gql::Subscriptions::Ticket::AIAssistance::ArticleTranslationUpdates.trigger(
      data,
      arguments: { article_id: Gql::ZammadSchema.id_from_object(article), locale: }
    )
  end
end
