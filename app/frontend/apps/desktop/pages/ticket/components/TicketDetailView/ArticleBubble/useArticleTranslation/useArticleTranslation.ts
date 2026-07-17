// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { computed, ref, type Ref } from 'vue'

import type { TicketArticle } from '#shared/entities/ticket/types.ts'
import {
  EnumTicketArticleSenderName,
  type TicketAiAssistanceArticleTranslationUpdatesSubscription,
  type TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables,
} from '#shared/graphql/types.ts'
import { MutationHandler, SubscriptionHandler } from '#shared/server/apollo/handler/index.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import { useTicketAiAssistanceTranslateArticleMutation } from '#desktop/pages/ticket/graphql/mutations/ticketAIAssistanceTranslateArticle.api.ts'
import { useTicketAiAssistanceArticleTranslationUpdatesSubscription } from '#desktop/pages/ticket/graphql/subscriptions/ticketAIAssistanceArticleTranslationUpdates.api.ts'

export type ArticleTranslationState = 'idle' | 'loading' | 'translated' | 'error'

/**
 * Normalizes a locale to its primary language subtag, so that `hr`, `hr-HR`
 * and `hr_hr` all compare equal.
 */
export const normalizeLanguage = (locale?: string | null): string =>
  (locale ?? '').trim().toLowerCase().split(/[-_]/)[0]

export const useArticleTranslation = (article: Ref<TicketArticle>) => {
  const { config } = useApplicationStore()
  const session = useSessionStore()

  const state = ref<ArticleTranslationState>('idle')
  const translatedContent = ref<string | null>(null)
  const translatedContentType = ref<string | null>(null)

  const targetLocale = computed(
    () => session.user?.preferences?.locale || config.locale_default || 'en-us',
  )

  const isIncomingCustomerArticle = computed(
    () =>
      article.value.sender?.name === EnumTicketArticleSenderName.Customer &&
      !article.value.internal,
  )

  const detectedLanguage = computed(() => normalizeLanguage(article.value.detectedLanguage))

  const isForeignLanguage = computed(
    () =>
      // Absent or unreliable detection yields no language at all, in which case
      // the control stays hidden rather than guessing.
      !!detectedLanguage.value && detectedLanguage.value !== normalizeLanguage(targetLocale.value),
  )

  const hasTranslatableText = computed(() => !!article.value.bodyWithUrls?.trim())

  const isEnabled = computed(
    () => !!config.ai_assistance_article_translation && !!config.ai_provider,
  )

  const canTranslate = computed(
    () =>
      isEnabled.value &&
      isIncomingCustomerArticle.value &&
      isForeignLanguage.value &&
      hasTranslatableText.value,
  )

  const isTranslationShown = computed(() => state.value === 'translated')

  // Apollo composables must be created during setup, so the subscription is
  // built up front and only activated once a translation is actually requested.
  const isSubscriptionEnabled = ref(false)

  const applyTranslation = (
    translation?: {
      content: string
      contentType: string
    } | null,
  ) => {
    if (!translation) return false

    translatedContent.value = translation.content
    translatedContentType.value = translation.contentType
    state.value = 'translated'

    return true
  }

  const translationSubscription = new SubscriptionHandler(
    useTicketAiAssistanceArticleTranslationUpdatesSubscription(
      {
        articleId: article.value.id,
        locale: targetLocale.value,
      },
      () => ({ enabled: isSubscriptionEnabled.value }),
    ),
  )

  translationSubscription.onResult(({ data }) => {
    const result = data?.ticketAIAssistanceArticleTranslationUpdates
    if (!result) return

    if (result.error) {
      state.value = 'error'
      return
    }

    applyTranslation(result.translation)
  })

  const translateMutation = new MutationHandler(
    useTicketAiAssistanceTranslateArticleMutation(),
    // The inline error state of the control is the user facing feedback,
    // so no additional error notification is raised.
    { errorShowNotification: false },
  )

  const requestTranslation = async () => {
    state.value = 'loading'
    isSubscriptionEnabled.value = true

    try {
      const result = await translateMutation.send({ articleId: article.value.id })

      // A stored translation comes back immediately, otherwise the background
      // job delivers it through the subscription.
      applyTranslation(result?.ticketAIAssistanceTranslateArticle?.translation)
    } catch {
      state.value = 'error'
    }
  }

  const showTranslation = () => {
    // Re-use an already fetched translation instead of asking the provider again.
    if (translatedContent.value !== null) {
      state.value = 'translated'
      return
    }

    requestTranslation()
  }

  const showOriginal = () => {
    state.value = 'idle'
  }

  const toggleTranslation = () => {
    if (isTranslationShown.value) {
      showOriginal()
      return
    }

    showTranslation()
  }

  const retryTranslation = () => {
    translatedContent.value = null
    requestTranslation()
  }

  return {
    state,
    canTranslate,
    isTranslationShown,
    translatedContent,
    translatedContentType,
    targetLocale,
    toggleTranslation,
    retryTranslation,
    showOriginal,
  }
}
