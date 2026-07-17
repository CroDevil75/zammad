# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Ticket::AIAssistance::TranslateArticle do
  subject(:service) do
    described_class.with_current_user(current_user).execute(article:, locale: 'en-us')
  end

  let(:group)        { create(:group) }
  let(:current_user) { create(:agent, groups: [group]) }
  let(:ticket)       { create(:ticket, group:) }
  let(:article)      { create(:ticket_article, ticket:, body: '<p>Guten Tag</p>', content_type: 'text/html') }

  before do
    Setting.set('ai_assistance_article_translation', true)
    setup_ai_provider('open_ai', token: 'token')

    allow_any_instance_of(AI::Provider::OpenAI) # rubocop:disable RSpec/AnyInstance
      .to receive(:ask).and_return({ 'source_language' => 'de', 'content' => '<p>Good day</p>' })
  end

  it 'returns the translated article' do
    expect(service.content).to include('content' => '<p>Good day</p>')
  end

  it 'never sends other articles of the ticket to the provider' do
    other = create(:ticket_article, ticket:, body: 'Unrelated secret content')

    expect_any_instance_of(AI::Provider::OpenAI).to receive(:ask) do |_instance, args| # rubocop:disable RSpec/AnyInstance
      expect(args[:prompt_user]).not_to include(other.body)

      { 'source_language' => 'de', 'content' => '<p>Good day</p>' }
    end

    service
  end

  context 'when the feature is disabled' do
    before { Setting.set('ai_assistance_article_translation', false) }

    it 'raises a feature disabled error' do
      expect { service }.to raise_error(Service::CheckFeatureEnabled::FeatureDisabledError)
    end
  end

  context 'when no AI provider is configured' do
    before { unset_ai_provider }

    it 'raises a feature disabled error mentioning the provider' do
      expect { service }.to raise_error(Service::CheckFeatureEnabled::FeatureDisabledError, %r{AI provider is not configured})
    end
  end

  context 'when the user has no access to the ticket' do
    let(:current_user) { create(:agent) }

    it 'raises a forbidden error' do
      expect { service }.to raise_error(Exceptions::Forbidden)
    end
  end

  context 'when the user is the customer of the ticket' do
    let(:current_user) { create(:customer) }
    let(:ticket)       { create(:ticket, group:, customer: current_user) }

    it 'raises a forbidden error, because translation is an agent feature' do
      expect { service }.to raise_error(Exceptions::Forbidden)
    end
  end

  context 'when the article has no useful translatable text' do
    let(:article) { create(:ticket_article, ticket:, body: ' ', content_type: 'text/plain') }

    it 'returns nil without asking the provider' do
      expect_any_instance_of(AI::Provider::OpenAI).not_to receive(:ask) # rubocop:disable RSpec/AnyInstance

      expect(service).to be_nil
    end
  end

  describe 'throttling' do
    before { Rails.cache.clear }

    it 'raises once the limit is exceeded' do
      described_class::THROTTLE_LIMIT.times do |index|
        described_class
          .with_current_user(current_user)
          .execute(article: create(:ticket_article, ticket:, body: "<p>Text #{index}</p>", content_type: 'text/html'))
      end

      expect { service }.to raise_error(described_class::ThrottleLimitExceeded)
    end

    it 'does not throttle cache lookups' do
      allow(Rails.cache).to receive(:read).and_return(described_class::THROTTLE_LIMIT + 1)

      expect do
        described_class
          .with_current_user(current_user)
          .execute(article:, locale: 'en-us', persistence_strategy: :stored_only)
      end.not_to raise_error
    end
  end
end
