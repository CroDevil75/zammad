import * as Types from '#shared/graphql/types.ts';

import * as Mocks from '#tests/graphql/builders/mocks.ts'
import * as Operations from './ticketAIAssistanceTranslateArticle.api.ts'
import * as ErrorTypes from '#shared/types/error.ts'

export function mockTicketAiAssistanceTranslateArticleMutation(defaults: Mocks.MockDefaultsValue<Types.TicketAiAssistanceTranslateArticleMutation, Types.TicketAiAssistanceTranslateArticleMutationVariables>) {
  return Mocks.mockGraphQLResult(Operations.TicketAiAssistanceTranslateArticleDocument, defaults)
}

export function waitForTicketAiAssistanceTranslateArticleMutationCalls() {
  return Mocks.waitForGraphQLMockCalls<Types.TicketAiAssistanceTranslateArticleMutation>(Operations.TicketAiAssistanceTranslateArticleDocument)
}

export function mockTicketAiAssistanceTranslateArticleMutationError(message: string, extensions: {type: ErrorTypes.GraphQLErrorTypes }) {
  return Mocks.mockGraphQLResultWithError(Operations.TicketAiAssistanceTranslateArticleDocument, message, extensions);
}
