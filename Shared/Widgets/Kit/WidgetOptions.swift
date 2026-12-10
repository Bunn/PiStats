//
//  WidgetOptions.swift
//  PiStats widgets (iOS and macOS)
//
//  Choices shared by every platform's widget configuration.
//

import AppIntents
import Foundation
import WidgetKit

/// Lets one timeline provider serve each platform's configuration intents.
protocol PiholeWidgetIntent: WidgetConfigurationIntent {
    var selectedPiholeID: UUID? { get }
    var selectedPauseDuration: PauseDuration { get }
    var selectedListKind: TopListKind { get }
}

extension PiholeWidgetIntent {
    var selectedPauseDuration: PauseDuration { .fiveMinutes }
    var selectedListKind: TopListKind { .blockedDomains }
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

// MARK: - All Pi-holes

struct AllPiholesConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "All Pi-holes"
    static let description = IntentDescription("Choose how long the Pause All button pauses blocking.")

    @Parameter(title: "Pause For", default: .fiveMinutes)
    var pauseDuration: PauseDuration

    init() {}
}
