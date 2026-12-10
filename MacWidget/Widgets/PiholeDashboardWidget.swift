//
//  PiholeDashboardWidget.swift
//  PiStatsMacWidget
//
//  Everything at a glance: status, totals, the day's traffic, who and what
//  is being blocked, and (extra large) how the device itself is doing.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct PiholeDashboardWidget: Widget {
    static let kind = "dev.bunn.holestats.widget.dashboard"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind,
                               intent: PiholeWidgetConfiguration.self,
                               provider: PiholeProvider()) { entry in
            PiholeDashboardWidgetView(entry: entry)
        }
        .configurationDisplayName("Pi-hole Dashboard")
        .description("Totals, the last 24 hours, and the top blocked domains and clients.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
    }
}

struct PiholeDashboardWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            let state = BlockingState(snapshot, at: entry.date)
            Group {
                if family == .systemExtraLarge {
                    extraLarge(snapshot, state)
                } else {
                    large(snapshot, state)
                }
            }
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
            .statusBackground(state.tint)
        } else {
            NoPiholesView()
        }
    }

    // MARK: - Layouts

    private func large(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DashboardHeader(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration)
            StatTilesRow(totals: snapshot.totals)
            chartCard(snapshot, showsAxis: true)
                .frame(height: 118)
            HStack(alignment: .top, spacing: 12) {
                rankedSection(.blockedDomains, snapshot, limit: 4)
                rankedSection(.clients, snapshot, limit: 4)
            }
            Spacer(minLength: 0)
        }
        .opacity(state == .unreachable ? 0.75 : 1)
    }

    private func extraLarge(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            DashboardHeader(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration, showsDetails: true)
            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 10) {
                    StatTilesRow(totals: snapshot.totals)
                    chartCard(snapshot, showsAxis: true)
                        .frame(maxHeight: .infinity)
                    if let metrics = snapshot.metrics {
                        DeviceStrip(metrics: metrics, temperatureScale: entry.temperatureScale)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    rankedSection(.blockedDomains, snapshot, limit: 5)
                    rankedSection(.clients, snapshot, limit: 5)
                    Spacer(minLength: 0)
                }
                .frame(width: 260)
            }
        }
        .opacity(state == .unreachable ? 0.75 : 1)
    }

    // MARK: - Pieces

    private func chartCard(_ snapshot: PiholeWidgetSnapshot, showsAxis: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title: "Last 24 Hours", symbol: "chart.bar.fill", tint: Palette.queries)
                Spacer()
                ChartLegend()
            }
            HistoryChart(points: snapshot.history, showsAxis: showsAxis)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TintedFill(tint: .gray, opacity: 0.08)))
    }

    private func rankedSection(_ kind: TopListKind, _ snapshot: PiholeWidgetSnapshot, limit: Int) -> some View {
        Link(destination: WidgetBridge.detailURL(for: snapshot.id)) {
            VStack(alignment: .leading, spacing: 5) {
                SectionTitle(title: kind.title, symbol: kind.symbol, tint: kind.tint)
                RankedList(items: kind.items(in: snapshot), tint: kind.tint, limit: limit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct DashboardHeader: View {
    let snapshot: PiholeWidgetSnapshot
    let state: BlockingState
    let pauseDuration: PauseDuration
    var showsDetails = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            StatusGlyph(state: state, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    StatusLine(state: state)
                    if showsDetails {
                        Text(snapshot.address)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                .font(.caption)
            }
            Spacer(minLength: 8)
            if showsDetails {
                UpdatedLabel(date: snapshot.lastUpdated, isReachable: snapshot.isReachable)
            }
            if let button = BlockingButton(snapshot: snapshot, state: state, duration: pauseDuration, style: .compact) {
                button
            }
        }
    }
}

/// Temperature, load, memory and uptime, when system metrics are enabled.
struct DeviceStrip: View {
    let metrics: PiholeWidgetSnapshot.Metrics
    let temperatureScale: Int

    var body: some View {
        HStack(spacing: 6) {
            item("thermometer.medium", WidgetFormat.temperature(metrics.temperature, scale: temperatureScale), "Temperature")
            item("cpu", metrics.load.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—", "Load")
            item("memorychip", metrics.memoryUsed.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—", "Memory")
            item("power", WidgetFormat.uptime(metrics.uptime), "Uptime")
        }
    }

    private func item(_ symbol: String, _ value: String, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(TintedFill(tint: .gray, opacity: 0.08)))
    }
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
