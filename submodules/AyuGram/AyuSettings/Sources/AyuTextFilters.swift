import Foundation

/// Strips "zalgo" text: stacks of combining marks piled onto one character.
/// At most one combining mark is kept per base character, which leaves normal
/// accents alone. Returns nil when there was nothing to strip.
public func ayuStripZalgo(_ text: String) -> String? {
    var result = String.UnicodeScalarView()
    var marksOnCurrentBase = 0
    var removed = 0
    for scalar in text.unicodeScalars {
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .enclosingMark:
            marksOnCurrentBase += 1
            if marksOnCurrentBase > 1 {
                removed += 1
                continue
            }
        default:
            marksOnCurrentBase = 0
        }
        result.append(scalar)
    }
    // A couple of stray marks is not zalgo; only rewrite real stacks.
    return removed >= 3 ? String(result) : nil
}

/// Whether the user's own phone number should be masked right now (own
/// option, or streamer mode).
public var ayuShouldHideOwnPhone: Bool {
    let settings = AyuSettings.current
    return settings.hideOwnPhoneNumber || settings.streamerMode
}

public let ayuHiddenPhoneText = "+•• ••• ••• •• ••"

// MARK: - Local profile look (drawn on this device only)

/// The settings while the local profile look is on, else nil.
public var ayuLocalProfile: AyuSettingsData? {
    let settings = AyuSettings.current
    return settings.localProfileEnabled ? settings : nil
}

private func ayuNonEmpty(_ value: String?) -> String? {
    guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
        return nil
    }
    return trimmed
}

public var ayuLocalProfilePhone: String? {
    return ayuNonEmpty(ayuLocalProfile?.localProfilePhone)
}

public var ayuLocalProfileId: String? {
    return ayuNonEmpty(ayuLocalProfile?.localProfileId)
}

public var ayuLocalProfileLabel: String? {
    return ayuNonEmpty(ayuLocalProfile?.localProfileLabel)
}

public var ayuLocalProfileRating: Int32? {
    guard let text = ayuNonEmpty(ayuLocalProfile?.localProfileRating), let value = Int32(text) else {
        return nil
    }
    return max(1, min(9999, value))
}

public var ayuLocalProfileUsernames: [String] {
    guard let text = ayuLocalProfile?.localProfileUsernames else {
        return []
    }
    return text.components(separatedBy: CharacterSet(charactersIn: ", @\n")).filter { !$0.isEmpty }
}

/// The local balance in nano units, as the interface formats it.
public var ayuLocalProfileBalance: Int64? {
    guard let text = ayuNonEmpty(ayuLocalProfile?.localProfileBalance)?.replacingOccurrences(of: ",", with: "."), let value = Double(text), value.isFinite, value >= 0.0, value <= 1_000_000_000.0 else {
        return nil
    }
    return Int64((value * 1_000_000_000.0).rounded())
}
