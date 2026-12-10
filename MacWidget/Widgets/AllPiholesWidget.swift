//
//  AllPiholesWidget.swift
//  PiStatsMacWidget
//
//  For people with more than one Pi-hole: the whole network at a glance and a
//  single button to pause or resume all of them.
//

import PiStatsCore
import SwiftUI
import WidgetKit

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

struct AllPiholesWidgetView: View {
    let entry: FleetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.piholes.isEmpty {
            NoPiholesView()
        } else {
            let fleet = FleetSummary(piholes: entry.piholes, date: entry.date)
            Group {
                switch family {
                case .systemSmall: small(fleet)
                case .systemLarge: large(fleet)
                default: medium(fleet)
                }
            }
            .statusBackground(fleet.overallState.tint)
        }
    }

    // MARK: - Small

    private func small(_ fleet: FleetSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            FleetTitle(fleet: fleet, compact: true)

            Spacer(minLength: 6)

            HStack(spacing: 10) {
                BlockRing(percent: fleet.percentBlocked)
                    .frame(width: 46, height: 46)
                HeroNumber(value: WidgetFormat.compact(fleet.blocked), caption: "blocked today")
            }

            Spacer(minLength: 6)

            if let button = BlockingButton(fleet: fleet, duration: entry.pauseDuration) {
                button
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetBridge.manageURL)
    }

    // MARK: - Medium

    private func medium(_ fleet: FleetSummary) -> some View {
        let visible = Array(entry.piholes.prefix(3))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                FleetTitle(fleet: fleet)
                Spacer(minLength: 8)
                if let button = BlockingButton(fleet: fleet, duration: entry.pauseDuration, style: .compact) {
                    button
                }
            }

            VStack(spacing: 4) {
                ForEach(visible) { snapshot in
                    FleetRow(snapshot: snapshot, date: entry.date)
                }
            }

            Spacer(minLength: 0)

            if entry.piholes.count > visible.count {
                Text("+\(entry.piholes.count - visible.count) more")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .widgetURL(WidgetBridge.manageURL)
    }

    // MARK: - Large

    private func large(_ fleet: FleetSummary) -> some View {
        let visible = Array(entry.piholes.prefix(6))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                FleetTitle(fleet: fleet)
                Spacer(minLength: 8)
                if let button = BlockingButton(fleet: fleet, duration: entry.pauseDuration, style: .compact) {
                    button
                }
            }

            HStack(spacing: 6) {
                StatTile(title: "Queries", value: WidgetFormat.compact(fleet.queries),
                         symbol: "globe", tint: Palette.queries)
                StatTile(title: "Blocked", value: WidgetFormat.compact(fleet.blocked),
                         symbol: "hand.raised.fill", tint: Palette.blocked)
                StatTile(title: "Blocked %", value: WidgetFormat.percent(fleet.percentBlocked),
                         symbol: "chart.pie.fill", tint: Palette.percent)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(title: "Last 24 Hours, Combined")
                    Spacer()
                    ChartLegend()
                }
                HistoryChart(points: fleet.history, showsAxis: true)
            }
            // Fewer Pi-holes leave more room for the chart.
            .frame(minHeight: 86, maxHeight: .infinity)

            VStack(spacing: 3) {
                ForEach(visible) { snapshot in
                    FleetRow(snapshot: snapshot, date: entry.date, showsDetail: true)
                }
            }
        }
        .widgetURL(WidgetBridge.manageURL)
    }
}

private struct FleetTitle: View {
    let fleet: FleetSummary
    var compact = false

    var body: some View {
        HStack(spacing: 6) {
            StatusGlyph(state: fleet.overallState, size: compact ? 13 : 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(compact ? "\(fleet.piholes.count) Pi-holes" : "All Pi-holes")
                    .font(compact ? .system(size: 13, weight: .semibold) : .headline)
                    .lineLimit(1)
                Text(fleet.headline)
                    .font(.caption)
                    .foregroundStyle(fleet.overallState.tint)
                    .lineLimit(1)
            }
        }
    }
}

/// One Pi-hole in the list; clicking it opens its detail window.
private struct FleetRow: View {
    let snapshot: PiholeWidgetSnapshot
    let date: Date
    var showsDetail = false

    var body: some View {
        let state = BlockingState(snapshot, at: date)
        Link(destination: WidgetBridge.detailURL(for: snapshot.id)) {
            HStack(spacing: 8) {
                StatusGlyph(state: state, size: 13)
                VStack(alignment: .leading, spacing: 0) {
                    Text(snapshot.name)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    if showsDetail {
                        StatusLine(state: state)
                            .font(.caption2)
                    }
                }
                Spacer(minLength: 6)
                Sparkline(points: snapshot.history, tint: Palette.blocked)
                    .frame(width: showsDetail ? 90 : 64, height: 18)
                if showsDetail {
                    Text(WidgetFormat.compact(snapshot.totals?.queries))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
                Text(WidgetFormat.percent(snapshot.totals?.percentBlocked))
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(TintedFill(tint: .gray, opacity: 0.07)))
            .opacity(state == .unreachable ? 0.6 : 1)
        }
    }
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
