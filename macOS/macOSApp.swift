//
//  macOSApp.swift
//  macOS
//
//  Created by Fernando Bunn on 28/01/2025.
//

import SwiftUI
import PiStatsCore

extension Notification.Name {
    static let showAddPiholeSheet = Notification.Name("dev.bunn.PiStats.showAddPiholeSheet")
}

@main
struct macOSApp: App {
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    @StateObject private var prefs = MacPreferences()
    @StateObject private var dataManager = PiholeDataManager()

    init() {
        // Must run before preferences or Pi-holes are read from the app group.
        MacAppGroupMigration.migrateIfNeeded()
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(dataManager: dataManager, prefs: prefs)
                .frame(minWidth: LayoutConstants.App.menuBarExtraMinWidth)
        } label: {
            MenuBarIconView(dataManager: dataManager)
                .task {
                    dataManager.startUpdating()
                }
                .modifier(WidgetDeepLinkHandler())
                #if DEBUG
                .modifier(MacScreenshotStageModifier(dataManager: dataManager))
                #endif
        }
        .menuBarExtraStyle(.window)

        WindowGroup(id: AppIdentifiers.detailWindowSceneId, for: UUID.self) { piholeID in
            MacPiholeDetailWindow(dataManager: dataManager, prefs: prefs, piholeID: piholeID.wrappedValue)
        }
        .defaultSize(width: 880, height: 640)
        // Widget links are routed by WidgetDeepLinkHandler; don't spawn windows for them.
        .handlesExternalEvents(matching: [])

        WindowGroup(UserText.MenuBar.appName, id: AppIdentifiers.mainWindowSceneId) {
            MacMainView(prefs: prefs, dataManager: dataManager)
                .frame(
                    minWidth: LayoutConstants.App.windowMinWidth,
                    maxWidth: LayoutConstants.App.windowMaxWidth,
                    minHeight: LayoutConstants.App.windowMinHeight,
                    maxHeight: LayoutConstants.App.windowMaxHeight,
                )
        }
        .windowResizability(.contentSize)
        .handlesExternalEvents(matching: [])

        .commands {
            CommandMenu("Pi-hole") {
                Button(UserText.Commands.addPiholeMenu) {
                    NotificationCenter.default.post(name: .showAddPiholeSheet, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command])
            }
        }
    }
}
