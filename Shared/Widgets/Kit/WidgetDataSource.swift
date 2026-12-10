//
//  WidgetDataSource.swift
//  PiStats widgets (iOS and macOS)
//
//  Widgets read the snapshot the app keeps up to date while it runs. When the
//  app hasn't written recently, a widget talks to the Pi-hole itself and
//  shares the result through the same file, so other widgets reuse it
//  instead of each opening their own API session.
//

import Foundation
import PiStatsCore

enum WidgetDataSource {
    /// The app rewrites the file at least this often while it is running.
    private static let appHeartbeat: TimeInterval = 2 * 60
    /// Data older than this is refreshed live when the app is not running.
    private static let freshness: TimeInterval = 5 * 60

    struct Result {
        var piholes: [PiholeWidgetSnapshot]
        var temperatureScale: Int
        /// False when there are no Pi-holes configured in Pi Stats at all.
        var hasConfiguredPiholes: Bool
    }

    static func configuredPiholes() -> [Pihole] {
        DefaultPiholeStorage().restoreAllPiholes().sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// Snapshots for every configured Pi-hole, in a stable order.
    /// `liveRefresh` names the Pi-holes this widget shows; only those are
    /// fetched live, and only when the app isn't keeping the file fresh.
    static func load(liveRefresh: (([PiholeWidgetSnapshot]) -> [UUID])? = nil,
                     includeDetails: Bool = true) async -> Result {
        let file = PiholeWidgetSnapshotStore.load()
        let piholes = configuredPiholes()
        let snapshotsByID = Dictionary(file.piholes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        // Configured Pi-holes are the source of truth; snapshots fill in data.
        var snapshots: [PiholeWidgetSnapshot] = piholes.map { pihole in
            var snapshot = snapshotsByID[pihole.uuid]
                ?? PiholeWidgetSnapshot(id: pihole.uuid, name: pihole.name, address: pihole.address)
            snapshot.name = pihole.name
            snapshot.address = pihole.address
            return snapshot
        }

        let appIsPublishing = Date.now.timeIntervalSince(file.generatedAt) < appHeartbeat
        if !appIsPublishing, let liveRefresh {
            let wanted = Set(liveRefresh(snapshots))
            let stale = snapshots.filter { snapshot in
                wanted.contains(snapshot.id)
                    && (snapshot.lastUpdated.map { Date.now.timeIntervalSince($0) > freshness } ?? true)
            }
            if !stale.isEmpty {
                let refreshed = await fetchLive(stale, piholes: piholes, includeDetails: includeDetails)
                for snapshot in refreshed {
                    if let index = snapshots.firstIndex(where: { $0.id == snapshot.id }) {
                        snapshots[index] = snapshot
                    }
                    PiholeWidgetSnapshotStore.update(snapshot)
                }
            }
        }

        return Result(piholes: snapshots,
                      temperatureScale: temperatureScale(),
                      hasConfiguredPiholes: !piholes.isEmpty)
    }

    /// The app's setting, or the locale's convention when it was never set.
    static func temperatureScale() -> Int {
        if let stored = UserDefaults.shared().object(forKey: "temperatureScale") as? Int {
            return stored
        }
        return Locale.current.measurementSystem == .metric ? 0 : 1
    }

    // MARK: - Live fetch

    private static func fetchLive(_ stale: [PiholeWidgetSnapshot],
                                  piholes: [Pihole],
                                  includeDetails: Bool) async -> [PiholeWidgetSnapshot] {
        await withTaskGroup(of: PiholeWidgetSnapshot?.self) { group in
            for snapshot in stale {
                guard let pihole = piholes.first(where: { $0.uuid == snapshot.id }) else { continue }
                group.addTask {
                    await fetchLive(pihole, previous: snapshot, includeDetails: includeDetails)
                }
            }
            var results: [PiholeWidgetSnapshot] = []
            for await result in group {
                if let result { results.append(result) }
            }
            return results
        }
    }

    private static func fetchLive(_ pihole: Pihole,
                                  previous: PiholeWidgetSnapshot,
                                  includeDetails: Bool) async -> PiholeWidgetSnapshot {
        let client = PiholeAPIClient(pihole)
        var snapshot = previous

        do {
            async let statusRequest = client.fetchStatus()
            async let summaryRequest = client.fetchSummary()
            let (status, summary) = try await (statusRequest, summaryRequest)

            snapshot.status = status
            snapshot.totals = .init(summary)
            snapshot.isReachable = true
            snapshot.errorMessage = nil
            snapshot.lastUpdated = .now
            if status != .disabled { snapshot.pausedUntil = nil }
        } catch {
            Log.widget.error("Live refresh failed: \(String(describing: error), privacy: .public)")
            snapshot.isReachable = false
            snapshot.errorMessage = error.localizedDescription
            return snapshot
        }

        guard includeDetails else { return snapshot }

        // Details are best-effort: keep what we had if any of them fail.
        async let history = try? client.fetchHistory()
        async let domains = try? client.fetchTopDomains(count: PiholeWidgetSnapshot.rankedItemLimit)
        async let clients = try? client.fetchTopClients(count: PiholeWidgetSnapshot.rankedItemLimit)
        async let metrics: PiholeSystemMetrics? = pihole.systemMetricsEnabled ? (try? client.fetchSystemMetrics()) : nil

        if let history = await history, !history.isEmpty {
            snapshot.history = PiholeWidgetSnapshot.history(from: history)
        }
        if let domains = await domains {
            snapshot.topBlockedDomains = PiholeWidgetSnapshot.ranked(domains.topBlocked)
            snapshot.topPermittedDomains = PiholeWidgetSnapshot.ranked(domains.topPermitted)
        }
        if let clients = await clients {
            snapshot.topClients = PiholeWidgetSnapshot.ranked(clients.topActive)
            snapshot.topBlockedClients = PiholeWidgetSnapshot.ranked(clients.topBlocked)
        }
        if let metrics = await metrics {
            snapshot.metrics = .init(metrics)
        }
        return snapshot
    }
}
