//
//  MacAppDelegate.swift
//  PiStats
//
//  Owns the data manager and starts polling at launch, independently of the
//  menu bar icon: when people hide the icon, Pi Stats keeps running so the
//  widgets and notifications stay up to date.
//

import AppKit

@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    private(set) lazy var dataManager: PiholeDataManager = {
        // Preferences and Pi-holes live in the app group; move them there first.
        MacAppGroupMigration.migrateIfNeeded()
        return PiholeDataManager()
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        dataManager.startUpdating()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        WidgetDeepLinkRouter.shared.handle(urls)
    }

    /// Opening Pi Stats again while it runs without a menu bar icon is how
    /// people get back to it, so show the main window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            WidgetDeepLinkRouter.shared.pending = .manage
        }
        return true
    }
}
