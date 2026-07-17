// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { renderComponent } from '#tests/support/components/index.ts'
import { mockApplicationConfig } from '#tests/support/mock-applicationConfig.ts'
import { mockUserCurrent } from '#tests/support/mock-userCurrent.ts'
import { waitForNextTick } from '#tests/support/utils.ts'

import { createDummyArticle } from '#shared/entities/ticket-article/__tests__/mocks/ticket-articles.ts'
import { createDummyTicket } from '#shared/entities/ticket-article/__tests__/mocks/ticket.ts'
import { EnumTicketArticleSenderName } from '#shared/graphql/types.ts'

import { provideTicketInformationMocks } from '#desktop/entities/ticket/__tests__/mocks/provideTicketInformationMocks.ts'
import ArticleBubbleBody from '#desktop/pages/ticket/components/TicketDetailView/ArticleBubble/ArticleBubbleBody.vue'
import {
  mockTicketAiAssistanceTranslateArticleMutation,
  waitForTicketAiAssistanceTranslateArticleMutationCalls,
} from '#desktop/pages/ticket/graphql/mutations/ticketAIAssistanceTranslateArticle.mocks.ts'
import { getTicketAiAssistanceArticleTranslationUpdatesSubscriptionHandler } from '#desktop/pages/ticket/graphql/subscriptions/ticketAIAssistanceArticleTranslationUpdates.mocks.ts'

const ORIGINAL_BODY = '<p>Guten Tag, wie geht es Ihnen?</p>'
const TRANSLATED_BODY = '<p>Good day, how are you?</p>'

const createArticle = (options: Parameters<typeof createDummyArticle>[0] = {}) =>
  createDummyArticle({
    bodyWithUrls: ORIGINAL_BODY,
    contentType: 'text/html',
    senderName: EnumTicketArticleSenderName.Customer,
    detectedLanguage: 'de',
    ...options,
  })

const renderBody = (article: ReturnType<typeof createDummyArticle>) =>
  renderComponent(
    {
      components: { ArticleBubbleBody },
      setup: () => {
        provideTicketInformationMocks(createDummyTicket())
        return { article }
      },
      template:
        '<ArticleBubbleBody :article="article" :showMetaInformation="false" position="left" :inlineImages="[]"/>',
    },
    { router: true, store: true },
  )

beforeEach(() => {
  mockApplicationConfig({
    ai_provider: true,
    ai_assistance_article_translation: true,
    locale_default: 'en-us',
  })
  mockUserCurrent({ preferences: { locale: 'en-us' } })
})

describe('ArticleBubbleBody - inline translation', () => {
  describe('visibility of the control', () => {
    it('shows "See translation" for a foreign language customer article', async () => {
      const wrapper = renderBody(createArticle())

      expect(await wrapper.findByText('See translation')).toBeInTheDocument()
    })

    it('does not show the control for an agent article', () => {
      const wrapper = renderBody(createArticle({ senderName: EnumTicketArticleSenderName.Agent }))

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('does not show the control for an internal article', () => {
      const wrapper = renderBody(createArticle({ internal: true }))

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('does not show the control when the language matches the agent locale', () => {
      const wrapper = renderBody(createArticle({ detectedLanguage: 'en' }))

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('does not show the control when the language is unknown', () => {
      const wrapper = renderBody(createArticle({ detectedLanguage: null }))

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('normalizes locale variants, so "de" does not offer translation to "de-de"', () => {
      mockUserCurrent({ preferences: { locale: 'de-de' } })

      const wrapper = renderBody(createArticle({ detectedLanguage: 'de' }))

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('does not show the control when the feature is disabled', () => {
      mockApplicationConfig({
        ai_provider: true,
        ai_assistance_article_translation: false,
      })

      const wrapper = renderBody(createArticle())

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })

    it('does not show the control when no AI provider is configured', () => {
      mockApplicationConfig({
        ai_provider: false,
        ai_assistance_article_translation: true,
      })

      const wrapper = renderBody(createArticle())

      expect(wrapper.queryByText('See translation')).not.toBeInTheDocument()
    })
  })

  describe('translating', () => {
    it('shows a stored translation immediately and keeps the original untouched', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: {
          translation: {
            content: TRANSLATED_BODY,
            contentType: 'text/html',
            sourceLanguage: 'de',
            targetLocale: 'en-us',
          },
        },
      })

      const wrapper = renderBody(createArticle())

      await wrapper.events.click(await wrapper.findByText('See translation'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()
      await waitForNextTick()

      expect(await wrapper.findByText('Good day, how are you?')).toBeInTheDocument()
      // The original article body must remain rendered and unchanged.
      expect(wrapper.getByText('Guten Tag, wie geht es Ihnen?')).toBeInTheDocument()
      expect(await wrapper.findByText('See original')).toBeInTheDocument()
    })

    it('sets a loading state and does not toggle the article metadata', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: { translation: null },
      })

      const wrapper = renderBody(createArticle())

      const toggle = await wrapper.findByText('See translation')
      await wrapper.events.click(toggle)

      const control = wrapper.getByTestId('article-translation-toggle')
      expect(control).toHaveAttribute('aria-busy', 'true')
      expect(control).toHaveAttribute('aria-expanded', 'false')
    })

    it('renders a translation delivered through the subscription', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: { translation: null },
      })

      const wrapper = renderBody(createArticle())

      await wrapper.events.click(await wrapper.findByText('See translation'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()

      await getTicketAiAssistanceArticleTranslationUpdatesSubscriptionHandler().trigger({
        ticketAIAssistanceArticleTranslationUpdates: {
          translation: {
            content: TRANSLATED_BODY,
            contentType: 'text/html',
            sourceLanguage: 'de',
            targetLocale: 'en-us',
          },
          error: null,
        },
      })
      await waitForNextTick()

      expect(await wrapper.findByText('Good day, how are you?')).toBeInTheDocument()
    })

    it('collapses only the translation when "See original" is used', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: {
          translation: {
            content: TRANSLATED_BODY,
            contentType: 'text/html',
            sourceLanguage: 'de',
            targetLocale: 'en-us',
          },
        },
      })

      const wrapper = renderBody(createArticle())

      await wrapper.events.click(await wrapper.findByText('See translation'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()

      await wrapper.events.click(await wrapper.findByText('See original'))
      await waitForNextTick()

      expect(wrapper.getByTestId('article-translation')).not.toBeVisible()
      expect(wrapper.getByText('Guten Tag, wie geht es Ihnen?')).toBeInTheDocument()
      expect(await wrapper.findByText('See translation')).toBeInTheDocument()
    })

    it('can be operated with the keyboard', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: {
          translation: {
            content: TRANSLATED_BODY,
            contentType: 'text/html',
            sourceLanguage: 'de',
            targetLocale: 'en-us',
          },
        },
      })

      const wrapper = renderBody(createArticle())

      const toggle = await wrapper.findByTestId('article-translation-toggle')
      toggle.focus()
      await wrapper.events.keyboard('{Enter}')
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()
      await waitForNextTick()

      expect(await wrapper.findByText('Good day, how are you?')).toBeInTheDocument()
      expect(wrapper.getByTestId('article-translation-toggle')).toHaveAttribute(
        'aria-expanded',
        'true',
      )
    })
  })

  describe('error handling', () => {
    it('shows an inline error with a retry action when the subscription reports a failure', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: { translation: null },
      })

      const wrapper = renderBody(createArticle())

      await wrapper.events.click(await wrapper.findByText('See translation'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()

      await getTicketAiAssistanceArticleTranslationUpdatesSubscriptionHandler().trigger({
        ticketAIAssistanceArticleTranslationUpdates: {
          translation: null,
          error: { message: 'AI provider is not accessible', exception: 'StandardError' },
        },
      })
      await waitForNextTick()

      expect(await wrapper.findByTestId('article-translation-error')).toBeInTheDocument()
      expect(await wrapper.findByText('Retry')).toBeInTheDocument()
    })

    it('retries the translation and renders the result', async () => {
      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: { translation: null },
      })

      const wrapper = renderBody(createArticle())

      await wrapper.events.click(await wrapper.findByText('See translation'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()

      await getTicketAiAssistanceArticleTranslationUpdatesSubscriptionHandler().trigger({
        ticketAIAssistanceArticleTranslationUpdates: {
          translation: null,
          error: { message: 'boom', exception: 'StandardError' },
        },
      })
      await waitForNextTick()

      mockTicketAiAssistanceTranslateArticleMutation({
        ticketAIAssistanceTranslateArticle: {
          translation: {
            content: TRANSLATED_BODY,
            contentType: 'text/html',
            sourceLanguage: 'de',
            targetLocale: 'en-us',
          },
        },
      })

      await wrapper.events.click(await wrapper.findByText('Retry'))
      await waitForTicketAiAssistanceTranslateArticleMutationCalls()
      await waitForNextTick()

      expect(await wrapper.findByText('Good day, how are you?')).toBeInTheDocument()
    })
  })
})
