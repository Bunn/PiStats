//
//  WidgetTheme.swift
//  PiStatsMacWidget
//
//  Colors, number formatting and the blocking-state model every widget
//  shares, so they all speak the same visual language as the app.
//

import PiStatsCore
import SwiftUI
import WidgetKit

// MARK: - Palette

enum Palette {
    static let protected = Color("StatusOnline")
    static let paused = Color("StatusOffline")
    static let warning = Color("StatusWarning")
    static let blocked = Color("QueriesBlocked")
    static let queries = Color("TotalQueries")
    static let percent = Color("PercentBlocked")
    static let domains = Color("DomainsOnBlockList")
}

// MARK: - Formatting

enum WidgetFormat {
    static func compact(_ value: Int?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }

    static func percent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return (value / 100).formatted(.percent.precision(.fractionLength(value >= 10 ? 0...1 : 1...1)))
    }

    static func temperature(_ celsius: Double?, scale: Int) -> String {
        guard let celsius else { return "—" }
        let measurement = Measurement(value: celsius, unit: UnitTemperature.celsius)
            .converted(to: scale == 1 ? .fahrenheit : .celsius)
        return measurement.formatted(.measurement(width: .narrow, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    static func uptime(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }
}

// MARK: - Blocking state

/// How a Pi-hole should look at a given moment of the timeline.
enum BlockingState: Equatable {
    case protected
    case paused(until: Date?)
    /// Only used for groups: some Pi-holes are paused, others aren't.
    case partiallyPaused
    case resuming
    case unreachable
    case connecting

    init(_ snapshot: PiholeWidgetSnapshot, at date: Date) {
        if !snapshot.isReachable {
            self = .unreachable
            return
        }
        switch snapshot.status {
        case .enabled:
            self = .protected
        case .disabled:
            if let until = snapshot.pausedUntil {
                self = until > date ? .paused(until: until) : .resuming
            } else {
                self = .paused(until: nil)
            }
        case .unknown:
            self = snapshot.lastUpdated == nil ? .connecting : .unreachable
        }
    }

    var tint: Color {
        switch self {
        case .protected, .resuming: Palette.protected
        case .paused: Palette.paused
        case .partiallyPaused, .unreachable, .connecting: Palette.warning
        }
    }

    var symbol: String {
        switch self {
        case .protected: "checkmark.shield.fill"
        case .paused: "xmark.shield.fill"
        case .partiallyPaused: "shield.lefthalf.filled"
        case .resuming: "arrow.clockwise.circle.fill"
        case .unreachable: "exclamationmark.shield.fill"
        case .connecting: "shield.lefthalf.filled"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .protected: "Protected"
        case .paused: "Paused"
        case .partiallyPaused: "Partially paused"
        case .resuming: "Resuming…"
        case .unreachable: "Unreachable"
        case .connecting: "Connecting…"
        }
    }

    var isPaused: Bool {
        if case .paused = self { return true }
        return false
    }

    /// Whether a Pause / Resume button makes sense right now.
    var canToggle: Bool {
        switch self {
        case .protected, .paused: true
        case .partiallyPaused, .resuming, .unreachable, .connecting: false
        }
    }
}

// MARK: - Top list presentation

extension TopListKind {
    var title: LocalizedStringKey {
        switch self {
        case .blockedDomains: "Top Blocked"
        case .permittedDomains: "Top Allowed"
        case .clients: "Most Active Clients"
        case .blockedClients: "Most Blocked Clients"
        }
    }

    var symbol: String {
        switch self {
        case .blockedDomains: "hand.raised.fill"
        case .permittedDomains: "checkmark.circle.fill"
        case .clients: "laptopcomputer.and.iphone"
        case .blockedClients: "person.crop.circle.badge.xmark"
        }
    }

    var tint: Color {
        switch self {
        case .blockedDomains: Palette.blocked
        case .permittedDomains: Palette.protected
        case .clients: Palette.queries
        case .blockedClients: Palette.percent
        }
    }

    func items(in snapshot: PiholeWidgetSnapshot) -> [PiholeWidgetSnapshot.RankedItem] {
        switch self {
        case .blockedDomains: snapshot.topBlockedDomains
        case .permittedDomains: snapshot.topPermittedDomains
        case .clients: snapshot.topClients
        case .blockedClients: snapshot.topBlockedClients
        }
    }
}

// MARK: - Fleet aggregation

struct FleetSummary {
    let piholes: [PiholeWidgetSnapshot]
    let date: Date

    var states: [BlockingState] { piholes.map { BlockingState($0, at: date) } }
    var protectedCount: Int { states.filter { $0 == .protected }.count }
    var pausedCount: Int { states.filter(\.isPaused).count }
    var unreachableCount: Int { states.filter { $0 == .unreachable }.count }

    var queries: Int? { sum(\.queries) }
    var blocked: Int? { sum(\.blocked) }

    var percentBlocked: Double? {
        guard let queries, let blocked, queries > 0 else { return nil }
        return Double(blocked) / Double(queries) * 100
    }

    /// Hourly history summed across every Pi-hole.
    var history: [PiholeWidgetSnapshot.HistoryPoint] {
        piholes.flatMap(\.history)
    }

    /// The state that best describes the whole group.
    var overallState: BlockingState {
        if piholes.isEmpty { return .connecting }
        if pausedCount > 0 {
            let soonest = states.compactMap { state -> Date? in
                if case .paused(let until) = state { return until }
                return nil
            }.min()
            return pausedCount == piholes.count ? .paused(until: soonest) : .partiallyPaused
        }
        if unreachableCount > 0 { return .unreachable }
        if protectedCount == piholes.count { return .protected }
        return .connecting
    }

    var headline: LocalizedStringKey {
        if pausedCount > 0, pausedCount < piholes.count {
            return "\(pausedCount) of \(piholes.count) paused"
        }
        if unreachableCount > 0 {
            return unreachableCount == piholes.count ? "Unreachable" : "\(unreachableCount) unreachable"
        }
        switch overallState {
        case .protected: return piholes.count == 1 ? "Protected" : "All protected"
        case .paused: return piholes.count == 1 ? "Paused" : "All paused"
        default: return overallState.title
        }
    }

    /// Resume when anything is paused, otherwise pause everything.
    var shouldResume: Bool { pausedCount > 0 }

    private func sum(_ keyPath: KeyPath<PiholeWidgetSnapshot.Totals, Int>) -> Int? {
        let values = piholes.compactMap { $0.totals?[keyPath: keyPath] }
        return values.isEmpty ? nil : values.reduce(0, +)
    }
}
