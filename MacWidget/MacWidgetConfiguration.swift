//
//  MacWidgetConfiguration.swift
//  PiStatsMacWidget
//
//  The Mac widgets' configuration: which Pi-hole, how long the pause button
//  pauses for, and which ranking a list widget shows.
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

extension PiholeWidgetConfiguration: PiholeWidgetIntent {
    var selectedPiholeID: UUID? { pihole?.id }
    var selectedPauseDuration: PauseDuration { pauseDuration }
}

extension TopListConfiguration: PiholeWidgetIntent {
    var selectedPiholeID: UUID? { pihole?.id }
    var selectedListKind: TopListKind { list }
}
