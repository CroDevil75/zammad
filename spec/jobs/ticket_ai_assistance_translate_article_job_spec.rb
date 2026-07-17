# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe TicketAIAssistanceTranslateArticleJob, :aggregate_failures, type: :job do
  let(:group)   { create(:group) }
  let(:user)    { create(:agent, groups: [group]) }
  let(:ticket)  { create(:ticket, group:) }
  let(:article) { create(:ticket_article, ticket:, body: '<p>Guten Tag</p>', content_type: 'text/html') }
  let(:locale)  { 'en-us' }

  before do
    Setting.set('ai_assistance_article_translation', true)
    setup_ai_provider('open_ai', token: 'token')
  end

  describe 'deduplication' do
    it 'does not enqueue a second job for the same article, locale and body version' do
      described_class.perform_later(article, locale, user)

      expect { described_class.perform_later(article, locale, user) }
        .not_to change(described_class.queue_adapter.enqueued_jobs, :size)
    end

    it 'enqueues a separate job for another target locale' do
      described_class.perform_later(article, locale, user)

      expect { described_class.perform_later(article, 'de-de', user) }
        .to change(described_class.queue_adapter.enqueued_jobs, :size).by(1)
    end

    it 'enqueues a new job once the body changed' do
      described_class.perform_later(article, locale, user)
      article.update!(body: '<p>Anderer Text</p>')

      expect { described_class.perform_later(article, locale, user) }
        .to change(described_class.queue_adapter.enqueued_jobs, :size).by(1)
    end
  end

  describe 'delivery' do
    it 'triggers the subscription with the translation' do
      allow(Service::Ticket::AIAssistance::TranslateArticle).to receive(:with_current_user).and_return(
        instance_double(Service::Ticket::AIAssistance::TranslateArticle,
                        execute: AI::Service::Result.new(content: { 'content' => '<p>Good day</p>' })),
      )
      allow(Gql::Subscriptions::Ticket::AIAssistance::ArticleTranslationUpdates).to receive(:trigger)

      described_class.perform_now(article, locale, user)

      expect(Gql::Subscriptions::Ticket::AIAssistance::ArticleTranslationUpdates)
        .to have_received(:trigger).with(
          { translation: { 'content' => '<p>Good day</p>' } },
          arguments: { article_id: Gql::ZammadSchema.id_from_object(article), locale: }
        )
    end

    it 'delivers provider errors through the subscription instead of raising' do
      allow(Service::Ticket::AIAssistance::TranslateArticle)
        .to receive(:with_current_user).and_raise(StandardError, 'provider exploded')
      allow(Gql::Subscriptions::Ticket::AIAssistance::ArticleTranslationUpdates).to receive(:trigger)

      expect { described_class.perform_now(article, locale, user) }.not_to raise_error

      expect(Gql::Subscriptions::Ticket::AIAssistance::ArticleTranslationUpdates)
        .to have_received(:trigger).with(
          { error: { message: 'provider exploded', exception: 'StandardError' } },
          arguments: { article_id: Gql::ZammadSchema.id_from_object(article), locale: }
        )
    end
  end
end
