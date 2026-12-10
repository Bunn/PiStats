//
//  Widgets.swift
//  PiStatsWidget
//
//  The iOS widget kinds. Their views live in Shared/Widgets/Kit and are shared
//  with the Mac widgets. The original kinds keep their identifiers and
//  configuration so widgets people already placed carry on working.
//

import SwiftUI
import WidgetKit

// MARK: - Pi-hole (status, chart, and dashboard)

struct PiStatsOverviewWidget: Widget {
    let kind = "ViewStatsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            PiholeOverviewView(entry: entry)
        }
        .configurationDisplayName("Pi-hole Stats")
        .description("See whether your Pi-hole is protecting you, and pause it with one tap.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}

private struct PiholeOverviewView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemLarge, .systemExtraLarge:
            PiholeDashboardWidgetView(entry: entry)
        default:
            PiholeStatusWidgetView(entry: entry)
        }
    }
}

// MARK: - Pi-hole Control

struct PiStatusControlWidget: Widget {
    let kind = "PiStatusControlWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            PiholeControlWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole Control")
        .description("Pause blocking for a minute, five, thirty, or an hour, and resume with one tap.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Top lists

struct PiTopDomainsWidget: Widget {
    let kind = "PiTopDomainsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            TopListWidgetView(entry: entry.showing(.blockedDomains))
        }
        .configurationDisplayName("Top Blocked Domains")
        .description("The domains your Pi-hole blocks most often.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct PiTopClientsWidget: Widget {
    let kind = "PiTopClientsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            TopListWidgetView(entry: entry.showing(.clients))
        }
        .configurationDisplayName("Top Clients")
        .description("The devices on your network that make the most queries.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private extension PiholeEntry {
    func showing(_ kind: TopListKind) -> PiholeEntry {
        var copy = self
        copy.listKind = kind
        return copy
    }
}

// MARK: - System Metrics

struct PiholeSystemMetricsWidget: Widget {
    let kind = "PiholeSystemMetricsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            SystemMetricsWidgetView(entry: entry)
        }
        .configurationDisplayName("System Metrics")
        .description("Temperature, load, memory, and uptime of the device running Pi-hole.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - All Pi-holes

struct AllPiholesWidget: Widget {
    let kind = "AllPiholesWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: AllPiholesConfiguration.self,
                               provider: FleetProvider()) { entry in
            AllPiholesWidgetView(entry: entry)
        }
        .configurationDisplayName("All Pi-holes")
        .description("Every Pi-hole at a glance, with one button to pause or resume them all.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Lock Screen

struct PiholeLockScreenWidget: Widget {
    let kind = "PiholeLockScreenWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: PiholeSelectionIntent.self,
                               provider: PiholeProvider<PiholeSelectionIntent>()) { entry in
            LockScreenWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole")
        .description("Your Pi-hole's status and what it blocked today, on the Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Previews

#Preview("Stats", as: .systemSmall) {
    PiStatsOverviewWidget()
} timeline: {
    SampleData.entry
    PiholeEntry(date: .now, snapshot: SampleData.cabin)
}

#Preview("Stats", as: .systemMedium) {
    PiStatsOverviewWidget()
} timeline: {
    SampleData.entry
}

#Preview("Dashboard", as: .systemLarge) {
    PiStatsOverviewWidget()
} timeline: {
    SampleData.entry
}

#Preview("Control", as: .systemMedium) {
    PiStatusControlWidget()
} timeline: {
    SampleData.entry
    PiholeEntry(date: .now, snapshot: SampleData.cabin)
}

#Preview("Top Domains", as: .systemSmall) {
    PiTopDomainsWidget()
} timeline: {
    SampleData.entry
}

#Preview("Metrics", as: .systemSmall) {
    PiholeSystemMetricsWidget()
} timeline: {
    SampleData.entry
}

#Preview("All", as: .systemMedium) {
    AllPiholesWidget()
} timeline: {
    SampleData.fleetEntry
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    PiholeLockScreenWidget()
} timeline: {
    SampleData.entry
    PiholeEntry(date: .now, snapshot: SampleData.cabin)
}
