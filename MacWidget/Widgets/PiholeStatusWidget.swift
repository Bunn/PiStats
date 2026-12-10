//
//  PiholeStatusWidget.swift
//  PiStatsMacWidget
//
//  The everyday widget: is it protecting me, how much did it block, and a
//  one-click pause.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct PiholeStatusWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.status"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: PiholeWidgetConfiguration.self,
                               provider: PiholeProvider()) { entry in
            PiholeStatusWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole")
        .description("See whether your Pi-hole is protecting you, and pause it with one click.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PiholeStatusWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            let state = BlockingState(snapshot, at: entry.date)
            Group {
                if family == .systemMedium {
                    HStack(spacing: 16) {
                        PiholeStatusSummary(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration)
                            .frame(maxWidth: 150)
                        PiholeHistoryPanel(snapshot: snapshot)
                    }
                } else {
                    PiholeStatusSummary(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration)
                }
            }
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
            .statusBackground(state.tint)
        } else {
            NoPiholesView()
        }
    }
}

/// Name, status, blocked ring and the pause button.
struct PiholeStatusSummary: View {
    let snapshot: PiholeWidgetSnapshot
    let state: BlockingState
    let pauseDuration: PauseDuration

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                StatusGlyph(state: state, size: 13)
                Text(snapshot.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            StatusLine(state: state)
                .font(.caption)
                .padding(.top, 1)

            Spacer(minLength: 6)

            HStack(spacing: 10) {
                BlockRing(percent: snapshot.totals?.percentBlocked)
                    .frame(width: 46, height: 46)
                HeroNumber(value: WidgetFormat.compact(snapshot.totals?.blocked),
                           caption: "blocked today")
            }
            .opacity(state == .unreachable ? 0.5 : 1)

            Spacer(minLength: 6)

            if let button = BlockingButton(snapshot: snapshot, state: state, duration: pauseDuration) {
                button
            } else {
                UpdatedLabel(date: snapshot.lastUpdated, isReachable: snapshot.isReachable)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// The last 24 hours, with the headline totals above it.
struct PiholeHistoryPanel: View {
    let snapshot: PiholeWidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(WidgetFormat.compact(snapshot.totals?.queries))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("queries today")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)

            HistoryChart(points: snapshot.history)
                .frame(maxHeight: .infinity)

            ChartLegend()
        }
    }
}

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
