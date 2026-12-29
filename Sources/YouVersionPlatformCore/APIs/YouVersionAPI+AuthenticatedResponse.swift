import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

extension YouVersionAPI {
    /// Sends a signed-in request without consulting the local cache and checks endpoint-specific success codes.
    static func authenticatedResponse(
        url: URL?,
        accessToken providedToken: String?,
        session: URLSession,
        method: String = "GET",
        body: Data? = nil,
        successStatuses: Set<Int> = [200]
    ) async throws -> (data: Data, statusCode: Int) {
        guard let accessToken = await YouVersionAPI.accessToken(providedToken: providedToken, session: session) else {
            throw YouVersionAPIError.missingAuthentication
        }
        guard let url else {
            throw URLError(.badURL)
        }
        var request = urlRequest(
            with: url, accessToken: accessToken, session: session, cachePolicy: .reloadIgnoringLocalCacheData
        )
        request.httpMethod = method
        request.httpBody = body
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await response(for: request, session: session)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw YouVersionAPIError.invalidResponse
        }
        guard successStatuses.contains(httpResponse.statusCode) else {
            throw error(for: httpResponse, data: data)
        }
        return (data, httpResponse.statusCode)
    }
}
