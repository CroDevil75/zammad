import * as Types from '#shared/graphql/types.ts';

import gql from 'graphql-tag';
import * as VueApolloComposable from '@vue/apollo-composable';
import * as VueCompositionApi from 'vue';
export type ReactiveFunction<TParam> = () => TParam;

export const TicketAiAssistanceTranslateArticleDocument = gql`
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
    `;
export function useTicketAiAssistanceTranslateArticleMutation(options: VueApolloComposable.UseMutationOptions<Types.TicketAiAssistanceTranslateArticleMutation, Types.TicketAiAssistanceTranslateArticleMutationVariables> | ReactiveFunction<VueApolloComposable.UseMutationOptions<Types.TicketAiAssistanceTranslateArticleMutation, Types.TicketAiAssistanceTranslateArticleMutationVariables>> = {}) {
  return VueApolloComposable.useMutation<Types.TicketAiAssistanceTranslateArticleMutation, Types.TicketAiAssistanceTranslateArticleMutationVariables>(TicketAiAssistanceTranslateArticleDocument, options);
}
export type TicketAiAssistanceTranslateArticleMutationCompositionFunctionResult = VueApolloComposable.UseMutationReturn<Types.TicketAiAssistanceTranslateArticleMutation, Types.TicketAiAssistanceTranslateArticleMutationVariables>;