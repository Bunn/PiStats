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
    @StateObject private var prefs: MacPreferences

    /// Owned by the app delegate, which starts polling at launch whether or
    /// not the menu bar icon is shown.
    private var dataManager: PiholeDataManager { appDelegate.dataManager }

    init() {
        // Must run before preferences or Pi-holes are read from the app group.
        MacAppGroupMigration.migrateIfNeeded()
        _prefs = StateObject(wrappedValue: MacPreferences())
    }

    /// SwiftUI writes this back while it updates the menu bar, even when
    /// nothing changed. Passing those writes on would publish a change,
    /// rebuild `body`, and loop forever, so only real changes go through.
    /// (People can also remove the icon by Command-dragging it away.)
    private var showInMenuBar: Binding<Bool> {
        Binding(
            get: { prefs.showInMenuBar },
            set: { newValue in
                if prefs.showInMenuBar != newValue {
                    prefs.showInMenuBar = newValue
                }
            }
        )
    }

    var body: some Scene {
        MenuBarExtra(isInserted: showInMenuBar) {
            PopoverView(dataManager: dataManager, prefs: prefs)
                .frame(minWidth: LayoutConstants.App.menuBarExtraMinWidth)
        } label: {
            MenuBarIconView(dataManager: dataManager)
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
                .modifier(WidgetDeepLinkHandler(isEnabled: !prefs.showInMenuBar))
        }
        .windowResizability(.contentSize)
        // With a menu bar icon its label routes widget links. Without one,
        // nothing could open a window, so let this one open for them.
        .handlesExternalEvents(matching: prefs.showInMenuBar ? [] : ["*"])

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
