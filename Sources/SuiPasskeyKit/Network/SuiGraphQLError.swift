/// Errors raised by ``SuiGraphQLClient``.
public enum SuiGraphQLError: Error, Equatable, Sendable {
    /// The endpoint answered with a non-2xx HTTP status.
    case httpStatus(Int)
    /// The endpoint rejected the request, with its messages.
    case rejected([String])
    /// The response did not have the expected shape.
    case malformedResponse
}
