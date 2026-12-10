//
//  SetPiholeBlockingIntent.swift
//  PiStats widgets (iOS and macOS)
//
//  The widgets' Pause / Resume buttons. They talk to the Pi-hole directly,
//  update the shared snapshot right away so every widget flips instantly, and
//  nudge the app to refresh.
//
//  On iOS this is compiled into BOTH the app and the widget extension and
//  conforms to LiveActivityIntent, so the system runs it in the app process,
//  the only place the "blocking paused" Live Activity can be started from
//  (see QuickDisableIntent).
//

import AppIntents
import Foundation
import PiStatsCore
import WidgetKit

struct SetPiholeBlockingIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Pi-hole Blocking"
    static let isDiscoverable = false

    /// Empty means every configured Pi-hole.
    @Parameter(title: "Pi-hole ID")
    var piholeID: String

    @Parameter(title: "Blocking Enabled")
    var enable: Bool

    /// 0 pauses until resumed by hand.
    @Parameter(title: "Pause Seconds", default: 0)
    var pauseSeconds: Int

    init() {}

    init(piholeID: UUID?, enable: Bool, pauseSeconds: Int? = nil) {
        self.piholeID = piholeID?.uuidString ?? ""
        self.enable = enable
        self.pauseSeconds = pauseSeconds ?? 0
    }

    func perform() async throws -> some IntentResult {
        let piholes = DefaultPiholeStorage().restoreAllPiholes()
        let targets = UUID(uuidString: piholeID).map { id in piholes.filter { $0.uuid == id } } ?? piholes
        guard !targets.isEmpty else {
            throw SetPiholeBlockingError.noPiholes
        }

        let timer = pauseSeconds > 0 ? pauseSeconds : nil
        let shouldEnable = enable
        let outcomes = await withTaskGroup(of: (UUID, PiholeStatus?).self) { group in
            for pihole in targets {
                group.addTask {
                    let client = PiholeAPIClient(pihole)
                    let status: PiholeStatus?
                    if shouldEnable {
                        status = try? await client.enable()
                    } else {
                        status = try? await client.disable(timer: timer)
                    }
                    return (pihole.uuid, status)
                }
            }
            var results: [UUID: PiholeStatus] = [:]
            for await (id, status) in group {
                if let status { results[id] = status }
            }
            return results
        }

        guard !outcomes.isEmpty else {
            throw SetPiholeBlockingError.unreachable
        }

        // Optimistically reflect the new state everywhere.
        let file = PiholeWidgetSnapshotStore.load()
        let pausedUntil = timer.map { Date.now.addingTimeInterval(TimeInterval($0)) }
        let updated: [PiholeWidgetSnapshot] = file.piholes.compactMap { snapshot in
            guard let status = outcomes[snapshot.id] else { return nil }
            var snapshot = snapshot
            snapshot.status = status
            snapshot.isReachable = true
            snapshot.errorMessage = nil
            snapshot.pausedUntil = status == .disabled ? pausedUntil : nil
            return snapshot
        }
        PiholeWidgetSnapshotStore.update(updated)

        #if os(iOS)
        if shouldEnable {
            await DisableActivityController().end()
        } else if let pausedUntil, outcomes.values.contains(.disabled) {
            DisableActivityController().start(until: pausedUntil)
        }
        #endif

        WidgetCenter.shared.reloadAllTimelines()
        WidgetBridge.postBlockingDidChange()
        return .result()
    }
}

#if os(iOS)
extension SetPiholeBlockingIntent: LiveActivityIntent {}
#endif

enum SetPiholeBlockingError: Error, CustomLocalizedStringResourceConvertible {
    case noPiholes
    case unreachable

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noPiholes: "Add a Pi-hole in Pi Stats first."
        case .unreachable: "Couldn't reach your Pi-hole."
        }
    }
}
