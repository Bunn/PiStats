//
//  WidgetComponents.swift
//  PiStatsMacWidget
//
//  Building blocks shared by every widget. Each one adapts to the desktop's
//  full-color, accented (tinted) and vibrant (unfocused) rendering modes.
//

import Charts
import PiStatsCore
import SwiftUI
import WidgetKit

// MARK: - Background

/// A calm surface with a soft glow in the current status color.
struct StatusBackdrop: View {
    let tint: Color

    var body: some View {
        ZStack {
            #if os(macOS)
            Color(nsColor: .windowBackgroundColor)
            #else
            Color(uiColor: .systemBackground)
            #endif
            RadialGradient(colors: [tint.opacity(0.20), tint.opacity(0)],
                           center: .topLeading,
                           startRadius: 0,
                           endRadius: 280)
        }
    }
}

extension View {
    func statusBackground(_ tint: Color) -> some View {
        containerBackground(for: .widget) { StatusBackdrop(tint: tint) }
    }
}

/// Tinted in full color; a neutral fill when the system recolors the widget.
struct TintedFill: ShapeStyle {
    let tint: Color
    var opacity: Double = 0.13

    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        guard environment.widgetRenderingMode == .fullColor else {
            return AnyShapeStyle(.quaternary)
        }
        // Tints read weaker on dark backgrounds.
        let strength = environment.colorScheme == .dark ? min(opacity * 1.6, 1) : opacity
        return AnyShapeStyle(tint.opacity(strength))
    }
}

// MARK: - Status

struct StatusGlyph: View {
    let state: BlockingState
    var size: CGFloat = 14

    var body: some View {
        Image(systemName: state.symbol)
            .font(.system(size: size, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(state.tint)
            .contentTransition(.symbolEffect(.replace))
            .widgetAccentable()
            .accessibilityHidden(true)
    }
}

/// "Protected", or "Paused · 4:12" with a live countdown.
struct StatusLine: View {
    let state: BlockingState

    var body: some View {
        Group {
            if case .paused(let until?) = state, until > .now {
                HStack(spacing: 3) {
                    Text(state.title)
                    Text("·")
                    Text(timerInterval: Date.now...until, countsDown: true)
                        .monospacedDigit()
                }
            } else {
                Text(state.title)
            }
        }
        .foregroundStyle(state.tint)
        .lineLimit(1)
    }
}

struct UpdatedLabel: View {
    let date: Date?
    let isReachable: Bool

    var body: some View {
        if let date {
            Text(isReachable ? "Updated \(date, style: .time)" : "Last seen \(date, style: .time)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
    }
}

// MARK: - Blocked ring

struct BlockRing: View {
    let percent: Double?
    var lineWidth: CGFloat = 6
    var showsLabel = true

    private var fraction: Double {
        min(max((percent ?? 0) / 100, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: percent == nil ? 0 : max(fraction, 0.015))
                .stroke(
                    AngularGradient(colors: [Palette.percent, Palette.blocked],
                                    center: .center,
                                    startAngle: .degrees(0),
                                    endAngle: .degrees(360 * max(fraction, 0.05))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .widgetAccentable()

            if showsLabel {
                Text(WidgetFormat.percent(percent))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(lineWidth + 2)
                    .contentTransition(.numericText())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(WidgetFormat.percent(percent)) of queries blocked"))
    }
}

// MARK: - Numbers

/// A big rounded number with a quiet caption underneath.
struct HeroNumber: View {
    let value: String
    let caption: LocalizedStringKey
    var size: CGFloat = 22

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

struct StatTile: View {
    let title: LocalizedStringKey
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .frame(height: 14)
                .widgetAccentable()
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(TintedFill(tint: tint)))
    }
}

struct StatTilesRow: View {
    let totals: PiholeWidgetSnapshot.Totals?

    var body: some View {
        HStack(spacing: 6) {
            StatTile(title: "Queries", value: WidgetFormat.compact(totals?.queries),
                     symbol: "globe", tint: Palette.queries)
            StatTile(title: "Blocked", value: WidgetFormat.compact(totals?.blocked),
                     symbol: "hand.raised.fill", tint: Palette.blocked)
            StatTile(title: "Blocked %", value: WidgetFormat.percent(totals?.percentBlocked),
                     symbol: "chart.pie.fill", tint: Palette.percent)
            StatTile(title: "Blocklist", value: WidgetFormat.compact(totals?.domainsOnList),
                     symbol: "list.bullet", tint: Palette.domains)
        }
    }
}

// MARK: - History chart

struct HourlyBucket: Identifiable {
    let hour: Date
    let blocked: Int
    let allowed: Int
    var id: Date { hour }

    static func make(from points: [PiholeWidgetSnapshot.HistoryPoint]) -> [HourlyBucket] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: points) {
            calendar.dateInterval(of: .hour, for: $0.timestamp)?.start ?? $0.timestamp
        }
        return grouped.map { hour, points in
            HourlyBucket(hour: hour,
                         blocked: points.reduce(0) { $0 + $1.blocked },
                         allowed: points.reduce(0) { $0 + $1.forwarded })
        }
        .sorted { $0.hour < $1.hour }
        .suffix(24)
    }
}

/// Stacked hourly bars: allowed queries with the blocked share on top.
struct HistoryChart: View {
    let points: [PiholeWidgetSnapshot.HistoryPoint]
    var showsAxis = false

    var body: some View {
        let buckets = HourlyBucket.make(from: points)
        if buckets.isEmpty {
            Text("History appears once Pi Stats has collected some data.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Chart(buckets) { bucket in
                BarMark(x: .value("Hour", bucket.hour, unit: .hour),
                        y: .value("Queries", bucket.allowed))
                    .foregroundStyle(Palette.queries.opacity(0.45))
                    .cornerRadius(1.5)
                BarMark(x: .value("Hour", bucket.hour, unit: .hour),
                        y: .value("Queries", bucket.blocked))
                    .foregroundStyle(Palette.blocked.gradient)
                    .cornerRadius(1.5)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                if showsAxis {
                    AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                        AxisValueLabel(format: .dateTime.hour(), centered: false)
                            .font(.system(size: 9))
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .chartXAxis(showsAxis ? .automatic : .hidden)
            .accessibilityLabel(Text("Queries over the last 24 hours"))
        }
    }
}

struct ChartLegend: View {
    var body: some View {
        HStack(spacing: 8) {
            legendItem("Blocked", Palette.blocked)
            legendItem("Allowed", Palette.queries.opacity(0.6))
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .fixedSize()
    }

    private func legendItem(_ title: LocalizedStringKey, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title)
        }
    }
}

/// A small blocked-queries trend line for list rows.
struct Sparkline: View {
    let points: [PiholeWidgetSnapshot.HistoryPoint]
    let tint: Color

    var body: some View {
        let buckets = HourlyBucket.make(from: points)
        if buckets.count > 1 {
            Chart(buckets) { bucket in
                AreaMark(x: .value("Hour", bucket.hour), y: .value("Blocked", bucket.blocked))
                    .foregroundStyle(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Hour", bucket.hour), y: .value("Blocked", bucket.blocked))
                    .foregroundStyle(tint)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .accessibilityHidden(true)
        } else {
            Color.clear
        }
    }
}

// MARK: - Ranked list

struct RankedList: View {
    let items: [PiholeWidgetSnapshot.RankedItem]
    let tint: Color
    var limit: Int = 5
    var rowHeight: CGFloat = 19
    var showsRank = false

    var body: some View {
        let visible = Array(items.prefix(limit))
        let maxCount = max(visible.first?.count ?? 1, 1)

        if visible.isEmpty {
            Text("Nothing to show yet")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(spacing: 3) {
                ForEach(Array(visible.enumerated()), id: \.offset) { index, item in
                    row(item, rank: index + 1, fraction: Double(item.count) / Double(maxCount))
                }
            }
        }
    }

    private func row(_ item: PiholeWidgetSnapshot.RankedItem, rank: Int, fraction: Double) -> some View {
        HStack(spacing: 6) {
            if showsRank {
                Text("\(rank)")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .frame(width: 14, alignment: .trailing)
            }
            Text(item.name)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            Text(WidgetFormat.compact(item.count))
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 6)
        .frame(height: rowHeight)
        .background(alignment: .leading) {
            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(TintedFill(tint: tint, opacity: 0.16))
                    .frame(width: max(proxy.size.width * fraction, 10))
            }
        }
    }
}

struct SectionTitle: View {
    let title: LocalizedStringKey
    var symbol: String?
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                    .widgetAccentable()
            }
            Text(title)
                .foregroundStyle(.secondary)
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
    }
}

// MARK: - Pause / Resume

struct BlockingButton: View {
    enum Style {
        /// Full-width capsule, for small widgets.
        case wide
        /// Hugs its label, for headers.
        case compact
    }

    let intent: SetPiholeBlockingIntent
    let isResume: Bool
    let duration: PauseDuration
    var style: Style = .wide
    var isAll = false

    var body: some View {
        Button(intent: intent) {
            Label { Text(title) } icon: { Image(systemName: isResume ? "play.fill" : "pause.fill") }
                .font(.caption.weight(.semibold))
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(tint)
                .frame(maxWidth: style == .wide ? .infinity : nil)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Capsule().fill(TintedFill(tint: tint, opacity: 0.16)))
                .contentShape(Capsule())
                .widgetAccentable()
        }
        .buttonStyle(.plain)
        .invalidatableContent()
    }

    private var tint: Color { isResume ? Palette.protected : Palette.paused }

    private var title: LocalizedStringKey {
        if isResume { return isAll ? "Resume All" : "Resume" }
        if let short = duration.shortLabel {
            return isAll ? "Pause All \(short)" : "Pause \(short)"
        }
        return isAll ? "Pause All" : "Pause"
    }
}

extension BlockingButton {
    /// Pause or resume one Pi-hole, depending on its state. `nil` when neither applies.
    init?(snapshot: PiholeWidgetSnapshot, state: BlockingState, duration: PauseDuration, style: Style = .wide) {
        guard state.canToggle else { return nil }
        let resume = state.isPaused
        self.init(intent: SetPiholeBlockingIntent(piholeID: snapshot.id, enable: resume, pauseSeconds: duration.seconds),
                  isResume: resume,
                  duration: duration,
                  style: style)
    }

    /// Pause or resume every Pi-hole at once.
    init?(fleet: FleetSummary, duration: PauseDuration, style: Style = .wide) {
        guard !fleet.piholes.isEmpty,
              fleet.unreachableCount < fleet.piholes.count else { return nil }
        let resume = fleet.shouldResume
        self.init(intent: SetPiholeBlockingIntent(piholeID: nil, enable: resume, pauseSeconds: duration.seconds),
                  isResume: resume,
                  duration: duration,
                  style: style,
                  isAll: true)
    }
}

// MARK: - Empty state

struct NoPiholesView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "shield.lefthalf.filled.slash")
                .font(.system(size: 26, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)
            Text("No Pi-holes yet")
                .font(.headline)
            Text("Add one in Pi Stats to see it here.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(WidgetBridge.manageURL)
        .containerBackground(for: .widget) { StatusBackdrop(tint: .secondary) }
    }
}
