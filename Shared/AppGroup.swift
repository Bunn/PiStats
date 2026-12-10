//
//  AppGroup.swift
//  PiStats
//
//  Created by Fernando Bunn on 23/06/2025.
//

import Foundation

struct AppGroup {
    #if os(macOS)
    /// macOS uses a team-prefixed app group shared by the menu bar app and its
    /// widget extension. The identifier is injected through Info.plist so it
    /// always matches the signing team (`$(TeamIdentifierPrefix)dev.bunn.holestats`).
    static let name: String = teamPrefixedInfoValue("PiStatsAppGroup") ?? "B2RUA6XMHC.dev.bunn.holestats"

    /// Before widgets existed the Mac app had no app group entitlement, so this
    /// suite lived inside the app's own sandbox container.
    static let legacyMacSuiteName = "group.dev.bunn.PiStatsMobile"

    /// Keychain access group shared by the app and the widget extension
    /// (`$(AppIdentifierPrefix)dev.bunn.holestats.shared`).
    static let keychainAccessGroup: String? = teamPrefixedInfoValue("PiStatsKeychainAccessGroup")

    /// Info.plist values built from `$(TeamIdentifierPrefix)…`. Unsigned builds
    /// leave the prefix empty; treat those as missing.
    private static func teamPrefixedInfoValue(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              let prefix = value.split(separator: ".").first,
              prefix.count == 10, prefix.allSatisfy({ $0.isUppercase || $0.isNumber }) else {
            return nil
        }
        return value
    }
    #else
    static let name = "group.dev.bunn.PiStatsMobile"
    #endif

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: name)
    }

    /// True when running inside an app extension (e.g. the widget).
    static let isRunningInExtension: Bool = Bundle.main.bundleURL.pathExtension == "appex"
}
