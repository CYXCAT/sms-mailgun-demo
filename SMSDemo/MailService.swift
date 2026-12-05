import Foundation

struct OutgoingEmail: Encodable {
    var to: [String]
    var subject: String
    var text: String
}

enum MailServiceError: LocalizedError {
    case missingRecipient
    case invalidResponse
    case server(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingRecipient: return "A recipient is required."
        case .invalidResponse: return "The server returned an invalid response."
        case .server(let status, let message): return "Error \(status): \(message)"
        }
    }
}

/// Sends email through the demo backend on Vercel, which calls Mailgun.
/// The Mailgun API key stays on the server, which only delivers to its allowlisted recipients.
struct MailService {
    private static let endpoint = URL(string: "https://smsdemo-mail-backend.vercel.app/api/send-email")!

    var session: URLSession = .shared

    func send(_ email: OutgoingEmail) async throws {
        var payload = email
        payload.to = email.to
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !payload.to.isEmpty else { throw MailServiceError.missingRecipient }

        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw MailServiceError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let message = (json?["error"] as? String)
                ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw MailServiceError.server(status: http.statusCode, message: message)
        }
    }
}
