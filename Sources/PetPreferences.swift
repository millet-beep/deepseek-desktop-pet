import AppKit

/// User-customisable pet preferences shared by the menu, the settings window
/// and the web layer.
struct LifeSchedule: Equatable {
    var morning: String
    var workStart: String
    var lunch: String
    var afternoonStart: String
    var workEnd: String
    var sleep: String

    static let defaults = LifeSchedule(
        morning: "08:30",
        workStart: "10:00",
        lunch: "12:00",
        afternoonStart: "14:00",
        workEnd: "19:00",
        sleep: "22:30"
    )

    static let orderedKeys = [
        "morning", "workStart", "lunch", "afternoonStart", "workEnd", "sleep"
    ]

    init(morning: String, workStart: String, lunch: String,
         afternoonStart: String, workEnd: String, sleep: String) {
        self.morning = morning
        self.workStart = workStart
        self.lunch = lunch
        self.afternoonStart = afternoonStart
        self.workEnd = workEnd
        self.sleep = sleep
    }

    init(snapshot: [String: Any], fallback: LifeSchedule = .defaults) {
        func value(_ key: String, _ defaultValue: String) -> String {
            guard let raw = snapshot[key] as? String else { return defaultValue }
            return Self.normalizedClock(raw) ?? defaultValue
        }
        self.init(
            morning: value("morning", fallback.morning),
            workStart: value("workStart", fallback.workStart),
            lunch: value("lunch", fallback.lunch),
            afternoonStart: value("afternoonStart", fallback.afternoonStart),
            workEnd: value("workEnd", fallback.workEnd),
            sleep: value("sleep", fallback.sleep)
        )
    }

    var dictionary: [String: String] {
        [
            "morning": morning,
            "workStart": workStart,
            "lunch": lunch,
            "afternoonStart": afternoonStart,
            "workEnd": workEnd,
            "sleep": sleep
        ]
    }

    var minutes: [String: Int] {
        [
            "morning": Self.clockMinutes(morning),
            "workStart": Self.clockMinutes(workStart),
            "lunch": Self.clockMinutes(lunch),
            "afternoonStart": Self.clockMinutes(afternoonStart),
            "workEnd": Self.clockMinutes(workEnd),
            "sleep": Self.clockMinutes(sleep)
        ]
    }

    var isChronological: Bool {
        let values = Self.orderedKeys.compactMap { minutes[$0] }
        guard values.count == Self.orderedKeys.count else { return false }
        for index in 1..<values.count where values[index] <= values[index - 1] {
            return false
        }
        return true
    }

    static func clockMinutes(_ value: String) -> Int {
        let parts = value.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute) else { return -1 }
        return hour * 60 + minute
    }

    /// Accepts `H:mm` and `HH:mm`, returning a canonical `HH:mm` string.
    static func normalizedClock(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        return String(format: "%02d:%02d", hour, minute)
    }
}

enum PetPreferences {
    private static var defaults: UserDefaults { UserDefaults.standard }

    private static let nameKey = "petName"
    private static let moveSpeedKey = "moveSpeed"
    private static let lifePrefix = "lifeSchedule."
    private static let avatarFileName = "custom-avatar.png"
    private static let defaultName = "小鲸"
    private static let minimumMoveSpeed = 0.5
    private static let maximumMoveSpeed = 2.0

    static var dataDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("ClaudePet", isDirectory: true)
    }

    static var customAvatarURL: URL {
        dataDirectory.appendingPathComponent(avatarFileName, isDirectory: false)
    }

    static var name: String {
        let raw = defaults.string(forKey: nameKey) ?? defaultName
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? defaultName : trimmed
        return String(resolved.prefix(20))
    }

    static func saveName(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? defaultName : String(trimmed.prefix(20))
        defaults.set(resolved, forKey: nameKey)
    }

    static var moveSpeed: Double {
        let value = defaults.object(forKey: moveSpeedKey) as? Double ?? 1.0
        return min(max(value, minimumMoveSpeed), maximumMoveSpeed)
    }

    static func saveMoveSpeed(_ value: Double) {
        let clamped = min(max(value, minimumMoveSpeed), maximumMoveSpeed)
        defaults.set(clamped, forKey: moveSpeedKey)
    }

    static var lifeSchedule: LifeSchedule {
        let schedule = LifeSchedule(
            morning: defaults.string(forKey: lifePrefix + "morning") ?? LifeSchedule.defaults.morning,
            workStart: defaults.string(forKey: lifePrefix + "workStart") ?? LifeSchedule.defaults.workStart,
            lunch: defaults.string(forKey: lifePrefix + "lunch") ?? LifeSchedule.defaults.lunch,
            afternoonStart: defaults.string(forKey: lifePrefix + "afternoonStart") ?? LifeSchedule.defaults.afternoonStart,
            workEnd: defaults.string(forKey: lifePrefix + "workEnd") ?? LifeSchedule.defaults.workEnd,
            sleep: defaults.string(forKey: lifePrefix + "sleep") ?? LifeSchedule.defaults.sleep
        )
        return schedule.isChronological ? schedule : .defaults
    }

    static func saveLifeSchedule(_ schedule: LifeSchedule) {
        for (key, value) in schedule.dictionary {
            defaults.set(value, forKey: lifePrefix + key)
        }
    }

    static var hasCustomAvatar: Bool {
        guard FileManager.default.fileExists(atPath: customAvatarURL.path) else { return false }
        return (try? Data(contentsOf: customAvatarURL).isEmpty) == false
    }

    static func avatarImage() -> NSImage? {
        guard hasCustomAvatar else { return nil }
        return NSImage(contentsOf: customAvatarURL)
    }

    static func avatarDataURL() -> String? {
        guard hasCustomAvatar,
              let data = try? Data(contentsOf: customAvatarURL),
              !data.isEmpty else { return nil }
        return "data:image/png;base64,\(data.base64EncodedString())"
    }

    /// Normalises the picked image to a transparent, reasonably small PNG so
    /// the bridge payload stays light and the pet keeps its soft edges.
    static func normalizedAvatarData(from url: URL, maxDimension: CGFloat = 512) throws -> Data {
        guard let image = NSImage(contentsOf: url) else {
            throw NSError(domain: "XiaojingSettings", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "无法读取这张图片。"
            ])
        }
        let size = image.size
        guard size.width > 0, size.height > 0 else {
            throw NSError(domain: "XiaojingSettings", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "图片尺寸无效。"
            ])
        }

        let longest = max(size.width, size.height)
        let scale = min(1, maxDimension / longest)
        let width = max(1, Int(round(size.width * scale)))
        let height = max(1, Int(round(size.height * scale)))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "XiaojingSettings", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "无法处理这张图片。"
            ])
        }
        rep.size = NSSize(width: width, height: height)

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(
            in: NSRect(x: 0, y: 0, width: width, height: height),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )

        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "XiaojingSettings", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "无法导出 PNG 图片。"
            ])
        }
        return data
    }

    static func saveCustomAvatar(_ data: Data) throws {
        try FileManager.default.createDirectory(
            at: dataDirectory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try data.write(to: customAvatarURL, options: [.atomic])
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: customAvatarURL.path
        )
    }

    static func removeCustomAvatar() {
        try? FileManager.default.removeItem(at: customAvatarURL)
    }
}
