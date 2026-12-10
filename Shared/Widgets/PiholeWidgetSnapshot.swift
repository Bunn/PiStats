//
//  PiholeWidgetSnapshot.swift
//  PiStats
//
//  A compact, Codable picture of each Pi-hole that the Mac menu bar app writes
//  into the shared app group while it polls. Widgets render from it instantly
//  and without opening extra API sessions on the Pi-hole. When the app is not
//  running, the widget refreshes it with a live fetch.
//

import Foundation
import PiStatsCore

// MARK: - Model

struct PiholeWidgetSnapshot: Codable, Hashable, Identifiable, Sendable {
    struct Totals: Codable, Hashable, Sendable {
        var queries: Int
        var blocked: Int
        var percentBlocked: Double
        var domainsOnList: Int
        var forwarded: Int
        var uniqueDomains: Int
    }

    struct HistoryPoint: Codable, Hashable, Sendable {
        var timestamp: Date
        var blocked: Int
        var forwarded: Int

        var total: Int { blocked + forwarded }
    }

    struct RankedItem: Codable, Hashable, Sendable {
        var name: String
        var count: Int
    }

    struct Metrics: Codable, Hashable, Sendable {
        /// Celsius.
        var temperature: Double?
        var load: Double?
        /// 0...1
        var memoryUsed: Double?
        var uptime: TimeInterval
    }

    var id: UUID
    var name: String
    var address: String
    var status: PiholeStatus
    var isReachable: Bool
    var errorMessage: String?
    var totals: Totals?
    var history: [HistoryPoint]
    var topBlockedDomains: [RankedItem]
    var topPermittedDomains: [RankedItem]
    var topClients: [RankedItem]
    var topBlockedClients: [RankedItem]
    var metrics: Metrics?
    /// Set when blocking was paused with a timer we know about.
    var pausedUntil: Date?
    /// Last time primary data (status + summary) was fetched successfully.
    var lastUpdated: Date?

    init(id: UUID,
         name: String,
         address: String,
         status: PiholeStatus = .unknown,
         isReachable: Bool = true,
         errorMessage: String? = nil,
         totals: Totals? = nil,
         history: [HistoryPoint] = [],
         topBlockedDomains: [RankedItem] = [],
         topPermittedDomains: [RankedItem] = [],
         topClients: [RankedItem] = [],
         topBlockedClients: [RankedItem] = [],
         metrics: Metrics? = nil,
         pausedUntil: Date? = nil,
         lastUpdated: Date? = nil) {
        self.id = id
        self.name = name
        self.address = address
        self.status = status
        self.isReachable = isReachable
        self.errorMessage = errorMessage
        self.totals = totals
        self.history = history
        self.topBlockedDomains = topBlockedDomains
        self.topPermittedDomains = topPermittedDomains
        self.topClients = topClients
        self.topBlockedClients = topBlockedClients
        self.metrics = metrics
        self.pausedUntil = pausedUntil
        self.lastUpdated = lastUpdated
    }

    /// The pause end date, only while it is still in the future.
    func activePause(at date: Date = .now) -> Date? {
        guard status == .disabled, let pausedUntil, pausedUntil > date else { return nil }
        return pausedUntil
    }
}

struct PiholeWidgetSnapshotFile: Codable, Sendable {
    var generatedAt: Date
    /// Matches `TemperatureScale.rawValue`; 0 = Celsius, 1 = Fahrenheit.
    var temperatureScale: Int
    var piholes: [PiholeWidgetSnapshot]

    static let empty = PiholeWidgetSnapshotFile(generatedAt: .distantPast, temperatureScale: 0, piholes: [])
}

// MARK: - Building from API models

extension PiholeWidgetSnapshot.Totals {
    init(_ summary: PiholeSummary) {
        self.init(queries: summary.queries,
                  blocked: summary.adsBlocked,
                  percentBlocked: summary.adsPercentageToday,
                  domainsOnList: summary.domainsBeingBlocked,
                  forwarded: summary.queriesForwarded,
                  uniqueDomains: summary.uniqueDomains)
    }
}

extension PiholeWidgetSnapshot.Metrics {
    init(_ metrics: PiholeSystemMetrics) {
        self.init(temperature: metrics.socTemperature,
                  load: metrics.loadAverage.first,
                  memoryUsed: metrics.memory.usedFraction,
                  uptime: metrics.uptime)
    }
}

extension PiholeWidgetSnapshot {
    static let rankedItemLimit = 10

    static func history(from items: [HistoryItem]?) -> [HistoryPoint] {
        (items ?? []).map { HistoryPoint(timestamp: $0.timestamp, blocked: $0.blocked, forwarded: $0.forwarded) }
    }

    static func ranked(_ domains: [TopDomainItem]?) -> [RankedItem] {
        (domains ?? []).prefix(rankedItemLimit).map { RankedItem(name: $0.domain, count: $0.count) }
    }

    static func ranked(_ clients: [TopClientItem]?) -> [RankedItem] {
        (clients ?? []).prefix(rankedItemLimit).map { RankedItem(name: $0.displayName, count: $0.count) }
    }

    /// Everything except timestamps, used to decide whether a widget reload is worth it.
    var contentFingerprint: Int {
        var hasher = Hasher()
        hasher.combine(id)
        hasher.combine(name)
        hasher.combine(status)
        hasher.combine(isReachable)
        hasher.combine(errorMessage)
        hasher.combine(totals)
        hasher.combine(topBlockedDomains)
        hasher.combine(topClients)
        hasher.combine(pausedUntil)
        return hasher.finalize()
    }
}

// MARK: - Store

enum PiholeWidgetSnapshotStore {
    private static let fileName = "WidgetSnapshots.json"

    private static var fileURL: URL? {
        AppGroup.containerURL?
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(fileName)
    }

    static func load() -> PiholeWidgetSnapshotFile {
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL) else { return .empty }
        do {
            return try decoder.decode(PiholeWidgetSnapshotFile.self, from: data)
        } catch {
            Log.widget.error("Failed to decode widget snapshots: \(String(describing: error), privacy: .public)")
            return .empty
        }
    }

    static func save(_ file: PiholeWidgetSnapshotFile) {
        guard let fileURL else {
            Log.widget.error("App group container unavailable; widget snapshots not saved")
            return
        }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try encoder.encode(file).write(to: fileURL, options: .atomic)
        } catch {
            Log.widget.error("Failed to save widget snapshots: \(String(describing: error), privacy: .public)")
        }
    }

    /// Replaces (or inserts) a single Pi-hole's snapshot, keeping the rest.
    /// `generatedAt` is left alone: it is the app's heartbeat, and widgets use
    /// it to tell whether the app is running.
    static func update(_ snapshot: PiholeWidgetSnapshot) {
        update([snapshot])
    }

    static func update(_ snapshots: [PiholeWidgetSnapshot]) {
        var file = load()
        for snapshot in snapshots {
            if let index = file.piholes.firstIndex(where: { $0.id == snapshot.id }) {
                file.piholes[index] = snapshot
            } else {
                file.piholes.append(snapshot)
            }
        }
        save(file)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}

// MARK: - Cross-process signalling and deep links

enum WidgetBridge {
    /// Posted by the widget after it changes a Pi-hole's blocking state, so the
    /// menu bar app refreshes immediately instead of waiting for its next poll.
    static let blockingDidChangeNotification = "dev.bunn.holestats.widget.blockingDidChange"

    static func postBlockingDidChange() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(blockingDidChangeNotification as CFString),
            nil, nil, true
        )
    }

    static let urlScheme = "pistats"

    /// `pistats://pihole/<uuid>`: opens the detail window for a Pi-hole.
    static func detailURL(for id: UUID) -> URL {
        URL(string: "\(urlScheme)://pihole/\(id.uuidString)")!
    }

    /// `pistats://manage`: opens the main window (add / manage Pi-holes).
    static let manageURL = URL(string: "\(urlScheme)://manage")!

    enum Destination: Equatable {
        case detail(UUID)
        case manage
    }

    static func destination(for url: URL) -> Destination? {
        guard url.scheme == urlScheme else { return nil }
        switch url.host {
        case "pihole":
            guard let id = UUID(uuidString: url.lastPathComponent) else { return nil }
            return .detail(id)
        case "manage":
            return .manage
        default:
            return nil
        }
    }
}
