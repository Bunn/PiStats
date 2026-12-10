//
//  WidgetDeepLinkRouter.swift
//  PiStats
//
//  Clicking a widget opens `pistats://…`. The app delegate receives the URL and
//  hands it to this router; the always-present menu bar label observes it and
//  opens the matching window (it owns an `openWindow` environment value).
//

import AppKit
import Combine
import SwiftUI

@MainActor
final class WidgetDeepLinkRouter: ObservableObject {
    static let shared = WidgetDeepLinkRouter()

    /// Set until handled; observed with `onReceive`, which also delivers a
    /// value that arrived before the observer existed (cold launch).
    @Published var pending: WidgetBridge.Destination?

    func handle(_ urls: [URL]) {
        guard let destination = urls.lazy.compactMap(WidgetBridge.destination(for:)).first else { return }
        pending = destination
    }
}

final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            WidgetDeepLinkRouter.shared.handle(urls)
        }
    }
}

/// Attach to a view that lives for the whole app session.
struct WidgetDeepLinkHandler: ViewModifier {
    @ObservedObject private var router = WidgetDeepLinkRouter.shared
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onReceive(router.$pending.compactMap { $0 }) { destination in
            router.pending = nil
            NSApp.activate(ignoringOtherApps: true)

            switch destination {
            case .detail(let id):
                openWindow(id: AppIdentifiers.detailWindowSceneId, value: id)
            case .manage:
                if let window = NSApp.windows.first(where: { $0.title == UserText.MenuBar.appName && $0.isVisible }) {
                    window.makeKeyAndOrderFront(nil)
                } else {
                    openWindow(id: AppIdentifiers.mainWindowSceneId)
                }
            }
        }
    }
}
