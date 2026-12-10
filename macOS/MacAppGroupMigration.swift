//
//  MacAppGroupMigration.swift
//  PiStats
//
//  Widgets need to read the Pi-hole list and preferences, so the Mac app now
//  keeps them in a real app group container. Earlier versions had no app
//  group entitlement, which meant `UserDefaults(suiteName:)` stored everything
//  in a plain suite inside the app's own sandbox container. This copies those
//  values over once.
//

import Foundation
import PiStatsCore

enum MacAppGroupMigration {
    private static let didMigrateKey = "didMigrateToMacAppGroup"

    static func migrateIfNeeded() {
        guard !AppGroup.isRunningInExtension,
              AppGroup.name != AppGroup.legacyMacSuiteName,
              let destination = UserDefaults(suiteName: AppGroup.name),
              !destination.bool(forKey: didMigrateKey) else { return }

        let legacyValues = legacyDomain()
        var copied = 0
        for (key, value) in legacyValues where destination.object(forKey: key) == nil {
            destination.set(value, forKey: key)
            copied += 1
        }

        destination.set(true, forKey: didMigrateKey)
        Log.storage.info("Migrated \(copied, privacy: .public) preference values into the Mac app group")
    }

    /// Values stored by previous versions. Read from the persistent domain
    /// first; fall back to the plist file in case it is not loaded.
    private static func legacyDomain() -> [String: Any] {
        if let domain = UserDefaults.standard.persistentDomain(forName: AppGroup.legacyMacSuiteName),
           !domain.isEmpty {
            return domain
        }

        let fileURL = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Preferences/\(AppGroup.legacyMacSuiteName).plist")
        guard let data = try? Data(contentsOf: fileURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return [:]
        }
        return plist
    }
}
