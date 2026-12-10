//
//  WidgetConfiguration.swift
//  PiStatsMacWidget
//
//  What people can choose when they edit a widget: which Pi-hole, how long
//  the pause button pauses for, and which ranking a list widget shows.
//

import AppIntents
import Foundation
import PiStatsCore
import WidgetKit

// MARK: - Pi-hole entity

struct PiholeWidgetEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Pi-hole"
    static let defaultQuery = PiholeWidgetEntityQuery()

    let id: UUID
    let name: String
    let address: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(address)")
    }
}

struct PiholeWidgetEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [PiholeWidgetEntity] {
        allEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [PiholeWidgetEntity] {
        allEntities()
    }

    func defaultResult() async -> PiholeWidgetEntity? {
        allEntities().first
    }

    private func allEntities() -> [PiholeWidgetEntity] {
        WidgetDataSource.configuredPiholes().map {
            PiholeWidgetEntity(id: $0.uuid, name: $0.name, address: $0.address)
        }
    }
}

// MARK: - Pause duration

enum PauseDuration: String, AppEnum {
    case oneMinute
    case fiveMinutes
    case fifteenMinutes
    case thirtyMinutes
    case oneHour
    case indefinitely

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Pause Duration"
    static let caseDisplayRepresentations: [PauseDuration: DisplayRepresentation] = [
        .oneMinute: "1 minute",
        .fiveMinutes: "5 minutes",
        .fifteenMinutes: "15 minutes",
        .thirtyMinutes: "30 minutes",
        .oneHour: "1 hour",
        .indefinitely: "Until resumed",
    ]

    /// `nil` pauses until blocking is resumed by hand.
    var seconds: Int? {
        switch self {
        case .oneMinute: 60
        case .fiveMinutes: 5 * 60
        case .fifteenMinutes: 15 * 60
        case .thirtyMinutes: 30 * 60
        case .oneHour: 60 * 60
        case .indefinitely: nil
        }
    }

    /// Compact label for buttons, e.g. "5m".
    var shortLabel: String? {
        switch self {
        case .oneMinute: "1m"
        case .fiveMinutes: "5m"
        case .fifteenMinutes: "15m"
        case .thirtyMinutes: "30m"
        case .oneHour: "1h"
        case .indefinitely: nil
        }
    }
}

// MARK: - Ranked lists

enum TopListKind: String, AppEnum {
    case blockedDomains
    case permittedDomains
    case clients
    case blockedClients

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    static let caseDisplayRepresentations: [TopListKind: DisplayRepresentation] = [
        .blockedDomains: "Top blocked domains",
        .permittedDomains: "Top allowed domains",
        .clients: "Most active clients",
        .blockedClients: "Most blocked clients",
    ]
}

// MARK: - Configuration intents

struct PiholeWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Pi-hole"
    static let description = IntentDescription("Choose a Pi-hole and how long the Pause button pauses blocking.")

    @Parameter(title: "Pi-hole")
    var pihole: PiholeWidgetEntity?

    @Parameter(title: "Pause For", default: .fiveMinutes)
    var pauseDuration: PauseDuration

    init() {}

    init(pihole: PiholeWidgetEntity? = nil, pauseDuration: PauseDuration = .fiveMinutes) {
        self.pihole = pihole
        self.pauseDuration = pauseDuration
    }
}

struct AllPiholesConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "All Pi-holes"
    static let description = IntentDescription("Choose how long the Pause All button pauses blocking.")

    @Parameter(title: "Pause For", default: .fiveMinutes)
    var pauseDuration: PauseDuration

    init() {}
}

struct TopListConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Top List"
    static let description = IntentDescription("Choose a Pi-hole and the ranking to show.")

    @Parameter(title: "Pi-hole")
    var pihole: PiholeWidgetEntity?

    @Parameter(title: "Show", default: .blockedDomains)
    var list: TopListKind

    init() {}

    init(pihole: PiholeWidgetEntity? = nil, list: TopListKind) {
        self.pihole = pihole
        self.list = list
    }
}
