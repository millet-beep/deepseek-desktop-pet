import Foundation

/// Local-only configuration for the optional DeepSeek chat.
///
/// The API key is entered by the user in the app and stored in the local
/// `config.json` file with mode 0600. The app never reads the macOS Keychain,
/// so opening settings or the chat window cannot trigger a Keychain prompt.
struct DeepSeekConfig: Codable {
    var apiKey: String
    var baseURL: String
    var model: String

    enum CodingKeys: String, CodingKey {
        case apiKey = "api_key"
        case baseURL = "base_url"
        case model
    }

    static let defaults = DeepSeekConfig(
        apiKey: "",
        baseURL: "https://api.deepseek.com",
        model: "deepseek-flash"
    )

    init(apiKey: String, baseURL: String, model: String) {
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.model = model
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL)
            ?? Self.defaults.baseURL
        model = try container.decodeIfPresent(String.self, forKey: .model)
            ?? Self.defaults.model
    }

    var resolvedAPIKey: String {
        let environmentKey = ProcessInfo.processInfo.environment["DEEPSEEK_API_KEY"]?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !environmentKey.isEmpty { return environmentKey }
        return apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var resolvedBaseURL: String {
        let environmentBase = ProcessInfo.processInfo.environment["DEEPSEEK_BASE_URL"]?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let value = environmentBase.isEmpty ? baseURL : environmentBase
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaults.baseURL : trimmed
    }

    var resolvedModel: String {
        let environmentModel = ProcessInfo.processInfo.environment["DEEPSEEK_MODEL"]?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let value = environmentModel.isEmpty ? model : environmentModel
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaults.model : trimmed
    }

    var hasAPIKey: Bool {
        !resolvedAPIKey.isEmpty
    }
}

enum DeepSeekConfigStore {
    static let displayPath = "~/Library/Application Support/ClaudePet/config.json"

    /// Session-only consent. The app starts without access so opening settings
    /// or the chat window can ask before reading a locally stored key.
    private static var accessGranted = false

    static var localConfigFileExists: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    static var isAccessGranted: Bool {
        accessGranted
    }

    static func grantAccess() {
        accessGranted = true
    }

    static func revokeAccess() {
        accessGranted = false
    }

    static var directoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("ClaudePet", isDirectory: true)
    }

    static var fileURL: URL {
        directoryURL.appendingPathComponent("config.json", isDirectory: false)
    }

    static func ensureDirectory() throws {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: directoryURL.path
        )
    }

    static func load() -> DeepSeekConfig {
        guard accessGranted else { return .defaults }
        let config = (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode(DeepSeekConfig.self, from: $0) }
            ?? .defaults
        return environmentOverrides(config: config)
    }

    static func hasAPIKey() -> Bool {
        guard accessGranted else { return false }
        return load().hasAPIKey
    }

    /// Creates the directory and a template file if one does not exist yet.
    @discardableResult
    static func ensureTemplate() throws -> URL {
        try ensureDirectory()
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            let data = try JSONEncoder.pretty.encode(DeepSeekConfig.defaults)
            try data.write(to: fileURL, options: [.atomic])
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: fileURL.path
            )
        }
        return fileURL
    }

    static func saveAPIKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        // A manually entered key is an explicit grant to use the config file.
        accessGranted = true
        try ensureDirectory()

        var config = load()
        config.apiKey = trimmed
        if config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            config.baseURL = DeepSeekConfig.defaults.baseURL
        }
        if config.model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            config.model = DeepSeekConfig.defaults.model
        }

        let data = try JSONEncoder.pretty.encode(config)
        try data.write(to: fileURL, options: [.atomic])
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: fileURL.path
        )
    }

    /// Base/model environment variables are merged in for development builds,
    /// but never written back into the local config file. The API key itself
    /// is resolved by `DeepSeekConfig.resolvedAPIKey`.
    private static func environmentOverrides(config: DeepSeekConfig) -> DeepSeekConfig {
        var result = config
        if let base = ProcessInfo.processInfo.environment["DEEPSEEK_BASE_URL"],
           !base.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.baseURL = base
        }
        if let model = ProcessInfo.processInfo.environment["DEEPSEEK_MODEL"],
           !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.model = model
        }
        return result
    }
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
