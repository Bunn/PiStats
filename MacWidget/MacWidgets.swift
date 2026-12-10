//
//  MacWidgets.swift
//  PiStatsMacWidget
//
//  The Mac widget kinds. Their views live in Shared/Widgets/Kit.
//

import SwiftUI
import WidgetKit

struct PiholeStatusWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.status"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: PiholeWidgetConfiguration.self,
                               provider: PiholeProvider<PiholeWidgetConfiguration>()) { entry in
            PiholeStatusWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole")
        .description("See whether your Pi-hole is protecting you, and pause it with one click.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}


struct PiholeDashboardWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.dashboard"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: PiholeWidgetConfiguration.self,
                               provider: PiholeProvider<PiholeWidgetConfiguration>()) { entry in
            PiholeDashboardWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole Dashboard")
        .description("Totals, the last 24 hours, and the top blocked domains and clients.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
    }
}


struct AllPiholesWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.all"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: AllPiholesConfiguration.self,
                               provider: FleetProvider()) { entry in
            AllPiholesWidgetView(entry: entry)
        }
        .configurationDisplayName("All Pi-holes")
        .description("Every Pi-hole at a glance, with one button to pause or resume them all.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}


struct TopListWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.toplist"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: TopListConfiguration.self,
                               provider: PiholeProvider<TopListConfiguration>()) { entry in
            TopListWidgetView(entry: entry)
        }
        .configurationDisplayName("Top List")
        .description("Top blocked or allowed domains, or your busiest clients.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    PiholeStatusWidget()
} timeline: {
    SampleData.entry
    PiholeEntry(date: .now, snapshot: SampleData.cabin)
}

#Preview("Medium", as: .systemMedium) {
    PiholeStatusWidget()
} timeline: {
    SampleData.entry
    PiholeEntry(date: .now, snapshot: SampleData.cabin)
}

#Preview("Large", as: .systemLarge) {
    PiholeDashboardWidget()
} timeline: {
    SampleData.entry
}

#Preview("Extra Large", as: .systemExtraLarge) {
    PiholeDashboardWidget()
} timeline: {
    SampleData.entry
}

#Preview("Small", as: .systemSmall) {
    AllPiholesWidget()
} timeline: {
    SampleData.fleetEntry
}

#Preview("Medium", as: .systemMedium) {
    AllPiholesWidget()
} timeline: {
    SampleData.fleetEntry
}

#Preview("Large", as: .systemLarge) {
    AllPiholesWidget()
} timeline: {
    SampleData.fleetEntry
}

#Preview("Medium", as: .systemMedium) {
    TopListWidget()
} timeline: {
    SampleData.entry
}

#Preview("Large", as: .systemLarge) {
    TopListWidget()
} timeline: {
    SampleData.entry(listKind: .clients)
}
