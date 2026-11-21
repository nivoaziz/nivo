import AuthenticationServices
import CryptoKit
import UIKit

enum SpotifyError: LocalizedError {
    case notLoggedIn, missingClientID, unauthorized, http(Int)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn: "Bitte bei Spotify anmelden."
        case .missingClientID: "Bitte zuerst deine Spotify Client-ID eintragen."
        case .unauthorized: "Spotify-Anmeldung abgelaufen."
        case .http(let code): "Spotify antwortet mit Fehler \(code)."
        }
    }
}

/// Spotify-Login per OAuth (Authorization Code + PKCE) – ohne Client-Secret.
@MainActor
final class SpotifyAuth: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let redirectURI = "carlyrics://callback"
    private static let refreshKey = "spotify_refresh_token"
    private static let clientIDKey = "spotify_client_id"

    @Published private(set) var isLoggedIn = false
    @Published var clientID: String {
        didSet { UserDefaults.standard.set(clientID.trimmingCharacters(in: .whitespaces), forKey: Self.clientIDKey) }
    }

    private var accessToken: String?
    private var expiry = Date.distantPast
    private var webSession: ASWebAuthenticationSession?

    override init() {
        clientID = UserDefaults.standard.string(forKey: Self.clientIDKey) ?? ""
        super.init()
        isLoggedIn = Keychain.get(Self.refreshKey) != nil
    }

    private var trimmedClientID: String { clientID.trimmingCharacters(in: .whitespaces) }

    func login() async throws {
        guard !trimmedClientID.isEmpty else { throw SpotifyError.missingClientID }
        let verifier = Self.randomString(length: 64)
        let challenge = Self.base64url(Data(SHA256.hash(data: Data(verifier.utf8))))

        var comps = URLComponents(string: "https://accounts.spotify.com/authorize")!
        comps.queryItems = [
            .init(name: "client_id", value: trimmedClientID),
            .init(name: "response_type", value: "code"),
            .init(name: "redirect_uri", value: Self.redirectURI),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "code_challenge", value: challenge),
            .init(name: "scope", value: "user-read-currently-playing user-read-playback-state"),
        ]

        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let session = ASWebAuthenticationSession(url: comps.url!, callbackURLScheme: "carlyrics") { url, error in
                if let url { cont.resume(returning: url) } else { cont.resume(throwing: error ?? URLError(.cancelled)) }
            }
            session.presentationContextProvider = self
            webSession = session
            session.start()
        }

        guard let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw SpotifyError.notLoggedIn
        }
        try await requestToken([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "client_id": trimmedClientID,
            "code_verifier": verifier,
        ])
    }

    func logout() {
        Keychain.set(nil, for: Self.refreshKey)
        accessToken = nil
        expiry = .distantPast
        isLoggedIn = false
    }

    func invalidateAccessToken() { expiry = .distantPast }

    func validAccessToken() async throws -> String {
        if let token = accessToken, Date() < expiry { return token }
        guard let refresh = Keychain.get(Self.refreshKey) else { throw SpotifyError.notLoggedIn }
        try await requestToken([
            "grant_type": "refresh_token",
            "refresh_token": refresh,
            "client_id": trimmedClientID,
        ])
        guard let token = accessToken else { throw SpotifyError.notLoggedIn }
        return token
    }

    private func requestToken(_ params: [String: String]) async throws {
        var req = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        req.httpBody = params
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            if status == 400 && params["grant_type"] == "refresh_token" { logout() }
            throw SpotifyError.http(status)
        }

        struct TokenResponse: Decodable {
            let access_token: String
            let expires_in: Int
            let refresh_token: String?
        }
        let token = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = token.access_token
        expiry = Date().addingTimeInterval(Double(token.expires_in) - 60)
        if let refresh = token.refresh_token { Keychain.set(refresh, for: Self.refreshKey) }
        isLoggedIn = true
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
        }
    }

    private static func randomString(length: Int) -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<length).map { _ in chars.randomElement()! })
    }

    private static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
