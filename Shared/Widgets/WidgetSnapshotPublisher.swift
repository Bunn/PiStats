//
//  WidgetSnapshotPublisher.swift
//  PiStats
//
//  Mirrors what the app already knows about each Pi-hole (the Mac menu bar
//  app always, the iOS app while it's open) into the shared widget snapshot
//  file, and asks WidgetKit to reload sparingly:
//  immediately when something visible changes (blocking status, Pi-holes
//  added or removed), otherwise at most every few minutes.
//

import Combine
import Foundation
import PiStatsCore
import WidgetKit

@MainActor
final class WidgetSnapshotPublisher {
    private let updaters: () -> [PiholeSummaryDataUpdater]
    private let changes: AnyPublisher<Void, Never>
    private var cancellables = Set<AnyCancellable>()
    private var isStarted = false

    /// What a glance at a widget would show: status, names, pauses, reachability.
    private var lastVisibleSignature: [UUID: String]?
    /// Full content as of the last widget reload.
    private var reloadedFingerprints: [UUID: Int] = [:]
    private var lastWrite: Date = .distantPast
    private var lastReload: Date = .distantPast

    /// Numbers drift constantly; refresh the widgets for them at most this often.
    private let contentReloadInterval: TimeInterval = 5 * 60
    /// Keep the file reasonably fresh for the widgets' own scheduled reloads.
    private let minimumWriteInterval: TimeInterval = 30

    /// - Parameters:
    ///   - updaters: The Pi-holes currently known to the app.
    ///   - changes: Fires whenever any of their data may have changed.
    init(updaters: @escaping () -> [PiholeSummaryDataUpdater], changes: AnyPublisher<Void, Never>) {
        self.updaters = updaters
        self.changes = changes
    }

    deinit {
        CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                                Unmanaged.passUnretained(self).toOpaque())
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true

        changes
            .debounce(for: .seconds(1.5), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.publish() }
            .store(in: &cancellables)

        observeWidgetActions()
        publish()
    }

    /// Writes the current state and reloads every widget right away.
    func publishNow() {
        publish(forceReload: true)
    }

    // MARK: - Publishing

    private func publish(forceReload: Bool = false) {
        let previous = PiholeWidgetSnapshotStore.load()
        let previousByID = Dictionary(previous.piholes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let snapshots = updaters().map { makeSnapshot(from: $0, previous: previousByID[$0.pihole.uuid]) }
        let visibleSignature = Dictionary(snapshots.map { ($0.id, Self.visibleSignature(of: $0)) },
                                          uniquingKeysWith: { first, _ in first })
        let fingerprints = Dictionary(snapshots.map { ($0.id, $0.contentFingerprint) },
                                      uniquingKeysWith: { first, _ in first })

        let now = Date.now
        let visibleChange = visibleSignature != lastVisibleSignature

        // Counters tick on every poll; only visible changes justify writing right away.
        guard forceReload || visibleChange || now.timeIntervalSince(lastWrite) >= minimumWriteInterval else {
            return
        }

        PiholeWidgetSnapshotStore.save(PiholeWidgetSnapshotFile(
            generatedAt: now,
            temperatureScale: UserDefaults.shared().integer(forKey: PreferencesConstants.Keys.temperatureScale),
            piholes: snapshots
        ))
        lastWrite = now
        lastVisibleSignature = visibleSignature

        let contentReloadDue = fingerprints != reloadedFingerprints
            && now.timeIntervalSince(lastReload) >= contentReloadInterval
        if forceReload || visibleChange || contentReloadDue {
            WidgetCenter.shared.reloadAllTimelines()
            lastReload = now
            reloadedFingerprints = fingerprints
            Log.widget.info("Reloaded widgets (visible change: \(visibleChange, privacy: .public))")
        }
    }

    private static func visibleSignature(of snapshot: PiholeWidgetSnapshot) -> String {
        "\(snapshot.name)|\(snapshot.status.rawValue)|\(snapshot.isReachable)|\(snapshot.pausedUntil?.timeIntervalSince1970 ?? 0)"
    }

    private func makeSnapshot(from updater: PiholeSummaryDataUpdater,
                              previous: PiholeWidgetSnapshot?) -> PiholeWidgetSnapshot {
        let pihole = updater.pihole
        let summary = updater.summary

        // Right after launch the app has nothing yet; keep what the widget last showed.
        guard summary.hasPrimaryData || summary.hasPiholeError else {
            var kept = previous ?? PiholeWidgetSnapshot(id: pihole.uuid, name: pihole.name, address: pihole.address)
            kept.name = pihole.name
            kept.address = pihole.address
            return kept
        }

        let status: PiholeStatus = summary.hasLoadedStatus ? summary.status : (previous?.status ?? .unknown)

        // A pause started from the widget is only known through the snapshot file.
        var pausedUntil = summary.pausedUntil
        if pausedUntil == nil, status == .disabled, let previousPause = previous?.activePause() {
            pausedUntil = previousPause
        }

        func orPrevious<T>(_ value: [T], _ fallback: [T]?) -> [T] {
            value.isEmpty ? (fallback ?? []) : value
        }

        return PiholeWidgetSnapshot(
            id: pihole.uuid,
            name: pihole.name,
            address: pihole.address,
            status: status,
            isReachable: !summary.hasPiholeError,
            errorMessage: summary.hasPiholeError ? summary.currentError?.humanReadableMessage : nil,
            totals: summary.rawSummary.map(PiholeWidgetSnapshot.Totals.init) ?? previous?.totals,
            history: orPrevious(PiholeWidgetSnapshot.history(from: summary.history), previous?.history),
            topBlockedDomains: orPrevious(PiholeWidgetSnapshot.ranked(summary.topDomains?.topBlocked), previous?.topBlockedDomains),
            topPermittedDomains: orPrevious(PiholeWidgetSnapshot.ranked(summary.topDomains?.topPermitted), previous?.topPermittedDomains),
            topClients: orPrevious(PiholeWidgetSnapshot.ranked(summary.topClients?.topActive), previous?.topClients),
            topBlockedClients: orPrevious(PiholeWidgetSnapshot.ranked(summary.topClients?.topBlocked), previous?.topBlockedClients),
            metrics: summary.systemMetrics.map(PiholeWidgetSnapshot.Metrics.init) ?? (pihole.systemMetricsEnabled ? previous?.metrics : nil),
            pausedUntil: pausedUntil,
            lastUpdated: summary.lastSuccessfulRefresh ?? previous?.lastUpdated
        )
    }

    // MARK: - Widget → app

    /// When a widget button pauses or resumes blocking, refresh right away so
    /// the menu bar icon and popover catch up without waiting for the next poll.
    private func observeWidgetActions() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, _, _, _ in
                guard let observer else { return }
                let publisher = Unmanaged<WidgetSnapshotPublisher>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in await publisher.refreshAfterWidgetAction() }
            },
            WidgetBridge.blockingDidChangeNotification as CFString,
            nil,
            .deliverImmediately
        )
    }

    private func refreshAfterWidgetAction() async {
        let updaters = updaters()
        guard !updaters.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            for updater in updaters {
                group.addTask { await updater.refreshNow(includeSupplementaryData: false) }
            }
        }
    }
}
