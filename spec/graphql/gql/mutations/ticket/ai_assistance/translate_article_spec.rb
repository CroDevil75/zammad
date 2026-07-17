# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Gql::Mutations::Ticket::AIAssistance::TranslateArticle, :aggregate_failures, type: :graphql do
  context 'when translating an article', authenticated_as: :agent, performs_jobs: true do
    let(:agent)   { create(:agent, groups: [ticket.group]) }
    let(:ticket)  { create(:ticket) }
    let(:article) { create(:ticket_article, ticket:, body: '<p>Guten Tag</p>', content_type: 'text/html') }

    let(:query) do
      <<~MUTATION
        mutation ticketAIAssistanceTranslateArticle($articleId: ID!) {
          ticketAIAssistanceTranslateArticle(articleId: $articleId) {
            translation {
              content
              contentType
              sourceLanguage
              targetLocale
            }
          }
        }
      MUTATION
    end

    let(:variables) { { articleId: gql.id(article) } }

    before do
      allow(AI::Provider::ZammadAI).to receive(:ping!).and_return(true)

      Setting.set('ai_assistance_article_translation', true)
      setup_ai_provider

      gql.execute(query, variables:)
    end

    context 'without a stored translation' do
      it 'returns no translation and enqueues the background job' do
        expect(gql.result.data[:translation]).to be_nil
        expect(TicketAIAssistanceTranslateArticleJob).to have_been_enqueued.with(article, agent.locale || Locale.default, agent)
      end
    end

    context 'with a stored translation' do
      let(:agent) { create(:agent, groups: [ticket.group], locale: 'en-us') }

      before do
        create(:ai_stored_result,
               identifier:     'article_translate',
               related_object: article,
               locale:         Locale.find_by(locale: 'en-us'),
               version:        Digest::SHA256.hexdigest(article.body),
               content:        {
                 'content'         => '<p>Good day</p>',
                 'content_type'    => 'text/html',
                 'source_language' => 'de',
                 'target_locale'   => 'en-us',
               })

        gql.execute(query, variables:)
      end

      it 'returns the stored translation without enqueuing a job' do
        expect(gql.result.data[:translation]).to include('content' => '<p>Good day</p>', 'sourceLanguage' => 'de')
        expect(TicketAIAssistanceTranslateArticleJob).not_to have_been_enqueued
      end
    end

    context 'when the feature is disabled' do
      before do
        Setting.set('ai_assistance_article_translation', false)
        gql.execute(query, variables:)
      end

      it 'raises an error' do
        expect(gql.result.error_type).to eq(Exceptions::Forbidden)
      end
    end

    context 'when the agent has no access to the ticket' do
      let(:agent) { create(:agent) }

      it 'raises an error' do
        expect(gql.result.error_type).to eq(Exceptions::Forbidden)
      end
    end

    context 'when the user is not an agent', authenticated_as: :customer do
      let(:customer) { create(:customer) }

      it 'raises an error' do
        expect(gql.result.error_type).to eq(Exceptions::Forbidden)
      end
    end
  end
end
