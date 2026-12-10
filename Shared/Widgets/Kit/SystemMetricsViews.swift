//
//  SystemMetricsViews.swift
//  PiStats widgets (iOS and macOS)
//
//  How the device running Pi-hole is doing: temperature, load, memory and
//  uptime, tinted when a value runs hot.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct SystemMetricsWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            let state = BlockingState(snapshot, at: entry.date)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    StatusGlyph(state: state, size: 13)
                    Text(snapshot.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if family != .systemSmall {
                        UpdatedLabel(date: snapshot.lastUpdated, isReachable: snapshot.isReachable)
                    }
                }

                if let metrics = snapshot.metrics {
                    grid(metrics)
                        .opacity(state == .unreachable ? 0.5 : 1)
                } else {
                    Spacer(minLength: 0)
                    Label("Turn on system metrics for this Pi-hole in Pi Stats.", systemImage: "gauge.with.dots.needle.33percent")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
            .statusBackground(Palette.queries)
        } else {
            NoPiholesView()
        }
    }

    @ViewBuilder
    private func grid(_ metrics: PiholeWidgetSnapshot.Metrics) -> some View {
        let items = MetricItem.all(metrics, temperatureScale: entry.temperatureScale)
        if family == .systemSmall {
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow { tile(items[0]); tile(items[1]) }
                GridRow { tile(items[2]); tile(items[3]) }
            }
        } else {
            HStack(spacing: 6) {
                ForEach(items) { tile($0) }
            }
        }
    }

    private func tile(_ item: MetricItem) -> some View {
        let isSmall = family == .systemSmall
        return VStack(alignment: .leading, spacing: 2) {
            if !isSmall {
                icon(item)
            }
            Spacer(minLength: 0)
            Text(item.value)
                .font(.system(isSmall ? .headline : .title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            HStack(spacing: 3) {
                if isSmall {
                    icon(item)
                        .font(.caption2.weight(.semibold))
                }
                Text(isSmall ? item.shortTitle : item.title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(isSmall ? 7 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(TintedFill(tint: item.tint, opacity: 0.1)))
    }

    private func icon(_ item: MetricItem) -> some View {
        Image(systemName: item.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(item.tint)
            .widgetAccentable()
    }
}

private struct MetricItem: Identifiable {
    let title: LocalizedStringKey
    var shortTitle: LocalizedStringKey
    let value: String
    let symbol: String
    let tint: Color
    var id: String { symbol }

    static func all(_ metrics: PiholeWidgetSnapshot.Metrics, temperatureScale: Int) -> [MetricItem] {
        [
            MetricItem(title: "Temperature", shortTitle: "Temp.",
                       value: WidgetFormat.temperature(metrics.temperature, scale: temperatureScale),
                       symbol: "thermometer.medium",
                       tint: level(metrics.temperature, warn: 60, hot: 70)),
            MetricItem(title: "Load", shortTitle: "Load",
                       value: metrics.load.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—",
                       symbol: "cpu",
                       tint: level(metrics.load, warn: 1, hot: 2)),
            MetricItem(title: "Memory", shortTitle: "Memory",
                       value: metrics.memoryUsed.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—",
                       symbol: "memorychip",
                       tint: level(metrics.memoryUsed, warn: 0.6, hot: 0.8)),
            MetricItem(title: "Uptime", shortTitle: "Uptime",
                       value: WidgetFormat.uptime(metrics.uptime),
                       symbol: "power",
                       tint: Palette.queries),
        ]
    }

    private static func level(_ value: Double?, warn: Double, hot: Double) -> Color {
        guard let value else { return .secondary }
        if value >= hot { return Palette.paused }
        if value >= warn { return Palette.warning }
        return Palette.protected
    }
}
