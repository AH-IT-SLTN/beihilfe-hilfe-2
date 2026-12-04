import Foundation

/// Client for the eBeihilfe Hessen backend, modelled on the current web portal
/// (https://ebeihilfe.hessen.de, server release 2.10.x) running the legacy submission flow:
///
/// 1. `POST {token_endpoint}` — OAuth password grant with personal number and password.
/// 2. `GET  /api/user/salts` — hex salts for the credential hashes.
/// 3. `POST /api/data/antraege` (+ `Beihilfe-Legacy: 1`) — creates the application, returns `antragsId` and `concurrency`.
/// 4. `POST /api/data/antraege/{id}/seiten` — one multipart request per encrypted JPEG page.
/// 5. `PUT  /api/data/antraege/{id}` (+ `Beihilfe-Legacy: 1`) — counts and encrypted metadata, finishes the application.
actor EBeihilfeClient {
    /// Server addresses and OAuth client of the web portal. They are not compiled in but read from
    /// the portal's public `app-config.json` before every login, so a changed client secret or
    /// server address is picked up automatically. The last successfully loaded copy is kept and
    /// used only after the user acknowledged that the live file could not be loaded.
    struct Configuration: Codable, Sendable, Equatable {
        let authServer: URL
        let resourceServer: URL
        let clientID: String
        let clientSecret: String

        /// `DeviceOrigin` enum on the server: 1 = app, 2 = portal. The client belongs to the portal.
        static let deviceOrigin = 2
        static let portalConfigURL = URL(string: "https://ebeihilfe.hessen.de/app-config.json")!

        /// Parses the portal's `app-config.json`; only HTTPS server addresses are accepted.
        init?(appConfig data: Data) {
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let auth = (json["authServerUrl"] as? String).flatMap(URL.init(string:)),
                  let resource = (json["resourceServerUrl"] as? String).flatMap(URL.init(string:)),
                  auth.scheme == "https", resource.scheme == "https",
                  let clientID = json["clientId"] as? String, !clientID.isEmpty,
                  let clientSecret = json["clientSecret"] as? String else {
                return nil
            }
            self.authServer = auth
            self.resourceServer = resource
            self.clientID = clientID
            self.clientSecret = clientSecret
        }
    }

    /// Result of `resolveConfiguration()`: the configuration to use, plus a warning to show and
    /// have acknowledged when it is a stored copy instead of the live file.
    struct ResolvedConfiguration: Sendable {
        let configuration: Configuration
        let warning: String?
    }

    private struct StoredConfiguration: Codable {
        let configuration: Configuration
        let loadedAt: Date
    }

    private static let storedConfigurationKey = "ebeihilfe.lastPortalConfiguration"

    /// Loads the live portal configuration and remembers it. If that fails but an earlier copy
    /// exists, returns the copy together with a warning; without a copy the error is thrown.
    static func resolveConfiguration() async throws -> ResolvedConfiguration {
        do {
            let live = try await fetchLiveConfiguration()
            if let data = try? JSONEncoder().encode(StoredConfiguration(configuration: live, loadedAt: Date())) {
                UserDefaults.standard.set(data, forKey: storedConfigurationKey)
            }
            return ResolvedConfiguration(configuration: live, warning: nil)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            guard let data = UserDefaults.standard.data(forKey: storedConfigurationKey),
                  let stored = try? JSONDecoder().decode(StoredConfiguration.self, from: data) else {
                throw error
            }
            let date = stored.loadedAt.formatted(date: .abbreviated, time: .shortened)
            let warning = error.localizedDescription
                + "\n\nDie App kann die zuletzt geladenen Verbindungsdaten vom \(date) verwenden. Falls sie sich inzwischen geändert haben, schlägt die Anmeldung fehl."
            return ResolvedConfiguration(configuration: stored.configuration, warning: warning)
        }
    }

    private static func fetchLiveConfiguration() async throws -> Configuration {
        var request = URLRequest(url: Configuration.portalConfigURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw EBeihilfeError.portalUnreachable(error.localizedDescription)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw EBeihilfeError.portalUnreachable("HTTP \(status)")
        }
        guard let configuration = Configuration(appConfig: data) else {
            throw EBeihilfeError.configurationInvalid
        }
        return configuration
    }

    struct Stammdaten: Sendable, Equatable {
        var nachname = ""
        var vorname = ""
        var gebdat = ""
        var personalnummer = ""
        var email = ""

        var fullName: String {
            [vorname, nachname].filter { !$0.isEmpty }.joined(separator: " ")
        }
    }

    struct Quota: Sendable {
        let isLimited: Bool
        let applicationsLeftToday: Int?
        let limit: Int?
    }

    /// One document (Beleg) with its pages.
    struct Beleg: Sendable {
        let pages: [SubmissionPage]
    }

    enum Progress: Sendable {
        case loggingIn
        case creatingApplication
        case uploadingPage(current: Int, total: Int)
        case finishing
    }

    struct SubmissionResult: Sendable {
        let antragsID: String
        let belegeCount: Int
        let pagesCount: Int
    }

    private struct Session {
        let accessToken: String
        let refreshToken: String?
        /// Key material for end-to-end encryption, sent by the server as `sec`.
        let userSecret: String
        let hasPIN: Bool
        let pin: String

        var passphrase: String { userSecret + (hasPIN ? pin : "") }
    }

    private var configuration: Configuration?
    private let urlSession: URLSession
    private var session: Session?
    private var tokenEndpoint: URL?
    private var revocationEndpoint: URL?

    /// - Parameter configuration: fixed configuration; by default it is loaded from the portal on login.
    init(configuration: Configuration? = nil) {
        self.configuration = configuration
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.timeoutIntervalForRequest = 60
        self.urlSession = URLSession(configuration: sessionConfiguration)
    }

    // MARK: Login

    func login(_ credentials: EBeihilfeCredentials) async throws {
        let configuration = try await loadConfiguration()
        let endpoint = try await discoverTokenEndpoint(authServer: configuration.authServer)
        let form = [
            ("username", credentials.personalNumber),
            ("password", credentials.password),
            ("grant_type", "password"),
            ("client_id", configuration.clientID),
            ("client_secret", configuration.clientSecret)
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.formEncode(form).utf8)

        let json: Any
        do {
            json = try await sendForJSON(request)
        } catch EBeihilfeError.server(let status, let message) where status == 400 || status == 401 {
            // The identity server answers wrong credentials with 400 invalid_grant.
            throw EBeihilfeError.invalidCredentials(message)
        }
        guard let token = json as? [String: Any], let accessToken = token["access_token"] as? String else {
            throw EBeihilfeError.unexpectedResponse("Anmeldung")
        }

        let hasPIN = (token["haspin"] as? Bool) ?? true
        if hasPIN && credentials.pin.isEmpty {
            throw EBeihilfeError.pinRequired
        }

        session = Session(
            accessToken: accessToken,
            refreshToken: token["refresh_token"] as? String,
            userSecret: (token["sec"] as? String) ?? credentials.password,
            hasPIN: hasPIN,
            pin: credentials.pin
        )
    }

    /// Revokes the refresh token; best effort.
    func logout() async {
        guard let refreshToken = session?.refreshToken, let revocationEndpoint, let configuration else {
            session = nil
            return
        }
        session = nil

        var request = URLRequest(url: revocationEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.formEncode([
            ("client_id", configuration.clientID),
            ("client_secret", configuration.clientSecret),
            ("token", refreshToken)
        ]).utf8)
        _ = try? await urlSession.data(for: request)
    }

    // MARK: Account data

    /// Master data; every field except ids and timestamps arrives end-to-end encrypted as hex.
    func stammdaten() async throws -> Stammdaten {
        let session = try requireSession()
        let json = try await sendForJSON(apiRequest("data/stammdaten"))
        guard let fields = json as? [String: Any] else {
            throw EBeihilfeError.unexpectedResponse("Stammdaten")
        }

        func field(_ key: String) throws -> String {
            guard let hex = fields[key] as? String, !hex.isEmpty else { return "" }
            guard let payload = EBeihilfeCrypto.data(fromHex: hex) else { return "" }
            let plain = try EBeihilfeCrypto.decrypt(payload, passphrase: session.passphrase)

            // Personal number and birth date are stored as single bytes, everything else as UTF-16.
            if key == "personalnummer" || key == "gebdat" {
                if let latin1 = String(data: plain, encoding: .isoLatin1), !latin1.contains("\0") {
                    return latin1
                }
            }
            return EBeihilfeCrypto.string(fromUTF16LittleEndian: plain)
        }

        do {
            return Stammdaten(
                nachname: try field("nachname"),
                vorname: try field("vorname"),
                gebdat: try field("gebdat"),
                personalnummer: try field("personalnummer"),
                email: try field("email")
            )
        } catch {
            throw EBeihilfeError.decryptionFailed
        }
    }

    func quota() async throws -> Quota {
        let json = try await sendForJSON(apiRequest("data/antraege/info"))
        let info = json as? [String: Any] ?? [:]
        return Quota(
            isLimited: (info["isLimited"] as? Bool) ?? false,
            applicationsLeftToday: info["antraegeLeftToday"] as? Int,
            limit: info["limit"] as? Int
        )
    }

    // MARK: Submission

    func submit(
        belege: [Beleg],
        metadata: EBeihilfeMetadata,
        progress: @Sendable (Progress) -> Void
    ) async throws -> SubmissionResult {
        let session = try requireSession()
        let filledBelege = belege.filter { !$0.pages.isEmpty }
        let totalPages = filledBelege.reduce(0) { $0 + $1.pages.count }
        guard totalPages > 0 else { throw EBeihilfeError.noPages }

        let quota = try await quota()
        if quota.isLimited, let left = quota.applicationsLeftToday, left <= 0 {
            throw EBeihilfeError.dailyLimitReached(quota.limit)
        }

        progress(.creatingApplication)
        let (antragsID, concurrency) = try await createApplication(session: session, antragsArt: metadata.antragsArt)

        do {
            var uploaded = 0
            for (belegIndex, beleg) in filledBelege.enumerated() {
                for (pageIndex, page) in beleg.pages.enumerated() {
                    try Task.checkCancellation()
                    progress(.uploadingPage(current: uploaded + 1, total: totalPages))
                    try await uploadPage(
                        page,
                        antragsID: antragsID,
                        belegNumber: belegIndex + 1,
                        pageNumber: pageIndex + 1,
                        concurrency: concurrency,
                        session: session
                    )
                    uploaded += 1
                }
            }

            progress(.finishing)
            let encryptedMetadata = try EBeihilfeCrypto.encrypt(
                EBeihilfeCrypto.utf16LittleEndian(metadata.jsonString()),
                passphrase: session.passphrase
            ).base64EncodedString()

            var request = try apiRequest("data/antraege/\(antragsID)", method: "PUT", legacy: true)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: [
                "belegeCount": filledBelege.count,
                "seitenCount": totalPages,
                "antragsArt": metadata.antragsArt.rawValue,
                "metadaten": encryptedMetadata,
                "concurrency": concurrency,
                "flags": [String]()
            ])
            _ = try await send(request)
        } catch {
            // Do not leave a half-uploaded application on the server.
            if let request = try? apiRequest("data/antraege/\(antragsID)", method: "DELETE") {
                _ = try? await urlSession.data(for: request)
            }
            throw error
        }

        return SubmissionResult(antragsID: antragsID, belegeCount: filledBelege.count, pagesCount: totalPages)
    }

    private func createApplication(session: Session, antragsArt: AntragsArt) async throws -> (String, Any) {
        let saltsJSON = try await sendForJSON(apiRequest("user/salts"))
        guard let salts = saltsJSON as? [String: Any],
              let passwordSaltHex = salts["passwordSalt"] as? String,
              let passwordSalt = EBeihilfeCrypto.data(fromHex: passwordSaltHex) else {
            throw EBeihilfeError.unexpectedResponse("Salts")
        }
        let pinSalt = (salts["pinSalt"] as? String).flatMap(EBeihilfeCrypto.data(fromHex:)) ?? Data()

        let passwordHash = try EBeihilfeCrypto.passwordHash(userSecret: session.userSecret, salt: passwordSalt)
        let pinHash: Any = session.hasPIN
            ? try EBeihilfeCrypto.pinHash(pin: session.pin, salt: pinSalt)
            : NSNull()

        var request = try apiRequest("data/antraege", method: "POST", legacy: true)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "passwordHash": passwordHash,
            "pinHash": pinHash,
            "deviceOrigin": Configuration.deviceOrigin,
            "flags": [String](),
            "antragsArt": antragsArt.rawValue
        ])

        let json = try await sendForJSON(request)
        guard let created = json as? [String: Any], let id = created["antragsId"], let concurrency = created["concurrency"] else {
            throw EBeihilfeError.unexpectedResponse("Antrag anlegen")
        }
        return ("\(id)", concurrency)
    }

    private func uploadPage(
        _ page: SubmissionPage,
        antragsID: String,
        belegNumber: Int,
        pageNumber: Int,
        concurrency: Any,
        session: Session
    ) async throws {
        let encrypted = try EBeihilfeCrypto.encrypt(page.jpegData, passphrase: session.passphrase)

        var form = MultipartForm()
        form.addField("antragsId", antragsID)
        form.addField("numberOfBelege", String(belegNumber))
        form.addField("numberOfSeite", String(pageNumber))
        form.addFile("data", fileName: "blob", contentType: "image/jpeg", data: encrypted)
        form.addField("dataType", "jpg")
        form.addField("thumbnail", page.thumbnailDataURL)
        form.addField("timestamp", "\(concurrency)")
        // BelegType.NOT_SET; accident receipts (1) are not supported here.
        form.addField("belegtyp", "0")

        var request = try apiRequest("data/antraege/\(antragsID)/seiten", method: "POST")
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.finalizedBody()
        request.timeoutInterval = 120
        _ = try await send(request)
    }

    // MARK: HTTP

    private func requireSession() throws -> Session {
        guard let session else { throw EBeihilfeError.notLoggedIn }
        return session
    }

    /// Uses the configuration passed in `init`, otherwise the live portal configuration — never the
    /// stored copy. Callers that want the acknowledged fallback use `resolveConfiguration()` first.
    private func loadConfiguration() async throws -> Configuration {
        if let configuration { return configuration }
        let live = try await Self.fetchLiveConfiguration()
        configuration = live
        return live
    }

    private func discoverTokenEndpoint(authServer: URL) async throws -> URL {
        if let tokenEndpoint { return tokenEndpoint }

        let discoveryURL = authServer.appendingPathComponent(".well-known/openid-configuration")
        let document = (try? await sendForJSON(URLRequest(url: discoveryURL))) as? [String: Any]

        let token = (document?["token_endpoint"] as? String).flatMap(URL.init(string:))
            ?? authServer.appendingPathComponent("connect/token")
        revocationEndpoint = (document?["revocation_endpoint"] as? String).flatMap(URL.init(string:))
            ?? authServer.appendingPathComponent("connect/revocation")
        tokenEndpoint = token
        return token
    }

    private func apiRequest(_ path: String, method: String = "GET", legacy: Bool = false) throws -> URLRequest {
        let session = try requireSession()
        guard let configuration else { throw EBeihilfeError.notLoggedIn }
        var request = URLRequest(url: configuration.resourceServer.appendingPathComponent("api/" + path))
        request.httpMethod = method
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if legacy {
            request.setValue("1", forHTTPHeaderField: "Beihilfe-Legacy")
        }
        return request
    }

    private func sendForJSON(_ request: URLRequest) async throws -> Any {
        let data = try await send(request)
        guard !data.isEmpty else { return [String: Any]() }
        do {
            return try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw EBeihilfeError.unexpectedResponse(request.url?.lastPathComponent ?? "Server")
        }
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw EBeihilfeError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw EBeihilfeError.unexpectedResponse(request.url?.lastPathComponent ?? "Server")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw EBeihilfeError.server(status: http.statusCode, message: Self.errorMessage(from: data))
        }
        return data
    }

    /// Reads the error shapes the portal understands: OAuth errors, `message`/`title`, or ASP.NET `errors`.
    private static func errorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let text = String(decoding: data.prefix(300), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
        for key in ["error_description", "message", "title", "Message", "exceptionMessage", "error"] {
            if let message = json[key] as? String, !message.isEmpty { return message }
        }
        if let errors = json["errors"] as? [String: Any] {
            for value in errors.values {
                if let first = (value as? [String])?.first { return first }
            }
        }
        return nil
    }

    private static func formEncode(_ fields: [(String, String)]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return fields
            .map { key, value in
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let encodedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(encodedKey)=\(encodedValue)"
            }
            .joined(separator: "&")
    }
}

enum EBeihilfeError: LocalizedError {
    case notLoggedIn
    case portalUnreachable(String)
    case configurationInvalid
    case invalidCredentials(String?)
    case pinRequired
    case noPages
    case dailyLimitReached(Int?)
    case decryptionFailed
    case network(String)
    case server(status: Int, message: String?)
    case unexpectedResponse(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:
            "Nicht bei eBeihilfe angemeldet."
        case .portalUnreachable(let detail):
            "Das eBeihilfe-Portal (ebeihilfe.hessen.de) ist nicht erreichbar. Bitte Internetverbindung prüfen oder später erneut versuchen.\n(\(detail))"
        case .configurationInvalid:
            "Die Verbindungsdaten des eBeihilfe-Portals haben sich geändert und können nicht gelesen werden. Bitte nach einem App-Update schauen."
        case .invalidCredentials(let message):
            "Anmeldung fehlgeschlagen. Bitte Dienstnummer und Passwort prüfen."
                + (message.map { "\n(\($0))" } ?? "")
        case .pinRequired:
            "Dein eBeihilfe-Konto nutzt eine PIN. Bitte die 6-stellige PIN im Profil hinterlegen."
        case .noPages:
            "Das Paket enthält keine Seiten zum Hochladen."
        case .dailyLimitReached(let limit):
            if let limit {
                "Das Tageslimit von \(limit) Anträgen ist erreicht. Bitte morgen erneut versuchen."
            } else {
                "Das Tageslimit für Anträge ist erreicht. Bitte morgen erneut versuchen."
            }
        case .decryptionFailed:
            "Die Daten vom Server konnten nicht entschlüsselt werden. Stimmt die PIN?"
        case .network(let message):
            "Keine Verbindung zu eBeihilfe: \(message)"
        case .server(let status, let message):
            if status == 401 {
                "Die Anmeldung ist abgelaufen. Bitte erneut versuchen."
            } else {
                "eBeihilfe meldet einen Fehler (HTTP \(status))" + (message.map { ": \($0)" } ?? ".")
            }
        case .unexpectedResponse(let step):
            "Unerwartete Antwort von eBeihilfe (\(step))."
        }
    }
}

/// Builds a `multipart/form-data` body.
private struct MultipartForm {
    let boundary = "----BeihilfeHilfe\(UUID().uuidString)"
    private var body = Data()

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }

    mutating func addField(_ name: String, _ value: String) {
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
    }

    mutating func addFile(_ name: String, fileName: String, contentType: String, data: Data) {
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"; filename=\"\(fileName)\"\r\nContent-Type: \(contentType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n".utf8))
    }

    func finalizedBody() -> Data {
        body + Data("--\(boundary)--\r\n".utf8)
    }
}
