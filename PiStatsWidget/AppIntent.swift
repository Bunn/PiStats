//
//  AppIntent.swift
//  PiStatsWidget
//
//  Created by Fernando Bunn on 29/06/2025.
//

import WidgetKit
import AppIntents
import PiStatsCore
import Foundation

// MARK: - Pihole Selection Intent

struct PiholeSelectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Select Pi-hole" }
    static var description = IntentDescription("Choose which Pi-hole to show, and how long its pause button pauses blocking.")
    
    @Parameter(title: "Pi-hole", default: nil)
    var pihole: PiholeEntity?

    @Parameter(title: "Pause For", default: .fiveMinutes)
    var pauseDuration: PauseDuration
}

extension PiholeSelectionIntent: PiholeWidgetIntent {
    var selectedPiholeID: UUID? { pihole.flatMap { UUID(uuidString: $0.id) } }
    var selectedPauseDuration: PauseDuration { pauseDuration }
}

// MARK: - Pihole Entity

struct PiholeEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Pi-hole"
    static var defaultQuery = PiholeQuery()
    
    let id: String
    let name: String
    let address: String
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
    
    init(pihole: Pihole) {
        self.id = pihole.uuid.uuidString
        self.name = pihole.name
        self.address = pihole.address
    }
}

// MARK: - Pihole Query

struct PiholeQuery: EntityQuery {
    func entities(for identifiers: [PiholeEntity.ID]) async throws -> [PiholeEntity] {
        let allPiholes = widgetPiholeStorage.restoreAllPiholes()
        return allPiholes.compactMap { pihole in
            if identifiers.contains(pihole.uuid.uuidString) {
                return PiholeEntity(pihole: pihole)
            }
            return nil
        }
    }
    
    func suggestedEntities() async throws -> [PiholeEntity] {
        let allPiholes = widgetPiholeStorage.restoreAllPiholes()
        Log.widget.info("Found \(allPiholes.count, privacy: .public) piholes in storage")
        return allPiholes.map { PiholeEntity(pihole: $0) }
    }
    
    func defaultResult() async -> PiholeEntity? {
        let allPiholes = widgetPiholeStorage.restoreAllPiholes()
        return allPiholes.first.map { PiholeEntity(pihole: $0) }
    }
}

// MARK: - Widget Storage

/// Widget-specific PiholeStorage instance for accessing Pi-hole data from widgets
let widgetPiholeStorage: PiholeStorage = widgetStorage

// MARK: - Intent Error

enum IntentError: Error, LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let message):
            return message
        }
    }
}
