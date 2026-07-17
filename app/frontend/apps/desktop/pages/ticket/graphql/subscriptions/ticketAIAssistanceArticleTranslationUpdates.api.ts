import * as Types from '#shared/graphql/types.ts';

import gql from 'graphql-tag';
import * as VueApolloComposable from '@vue/apollo-composable';
import * as VueCompositionApi from 'vue';
export type ReactiveFunction<TParam> = () => TParam;

export const TicketAiAssistanceArticleTranslationUpdatesDocument = gql`
    subscription ticketAIAssistanceArticleTranslationUpdates($articleId: ID!, $locale: String!) {
  ticketAIAssistanceArticleTranslationUpdates(
    articleId: $articleId
    locale: $locale
  ) {
    translation {
      content
      contentType
      sourceLanguage
      targetLocale
    }
    error {
      message
      exception
    }
  }
}
    `;
export function useTicketAiAssistanceArticleTranslationUpdatesSubscription(variables: Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables | VueCompositionApi.Ref<Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables> | ReactiveFunction<Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables>, options: VueApolloComposable.UseSubscriptionOptions<Types.TicketAiAssistanceArticleTranslationUpdatesSubscription, Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables> | VueCompositionApi.Ref<VueApolloComposable.UseSubscriptionOptions<Types.TicketAiAssistanceArticleTranslationUpdatesSubscription, Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables>> | ReactiveFunction<VueApolloComposable.UseSubscriptionOptions<Types.TicketAiAssistanceArticleTranslationUpdatesSubscription, Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables>> = {}) {
  return VueApolloComposable.useSubscription<Types.TicketAiAssistanceArticleTranslationUpdatesSubscription, Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables>(TicketAiAssistanceArticleTranslationUpdatesDocument, variables, options);
}
export type TicketAiAssistanceArticleTranslationUpdatesSubscriptionCompositionFunctionResult = VueApolloComposable.UseSubscriptionReturn<Types.TicketAiAssistanceArticleTranslationUpdatesSubscription, Types.TicketAiAssistanceArticleTranslationUpdatesSubscriptionVariables>;