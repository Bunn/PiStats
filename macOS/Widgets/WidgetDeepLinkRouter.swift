//
//  WidgetDeepLinkRouter.swift
//  PiStats
//
//  Clicking a widget opens `pistats://…`. The app delegate receives the URL and
//  hands it to this router; the menu bar label observes it and opens the
//  matching window (it owns an `openWindow` environment value). Without a menu
//  bar icon, the main window opens for the link and routes it instead.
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

/// Attach to the menu bar label, and to the main window for when the menu
/// bar icon is hidden.
struct WidgetDeepLinkHandler: ViewModifier {
    var isEnabled = true
    @ObservedObject private var router = WidgetDeepLinkRouter.shared
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content
            // A scene that handles external events gets the URL itself, and
            // the app delegate never sees it.
            .onOpenURL { url in
                guard isEnabled else { return }
                router.handle([url])
            }
            .onReceive(router.$pending.compactMap { $0 }) { destination in
                guard isEnabled else { return }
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
