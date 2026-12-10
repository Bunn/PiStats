//
//  LockScreenViews.swift
//  PiStatsWidget
//
//  Lock Screen and StandBy accessories: a blocked-share ring, a status line
//  with today's total, and an inline summary next to the clock.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct LockScreenWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                let state = BlockingState(snapshot, at: entry.date)
                switch family {
                case .accessoryCircular:
                    circular(snapshot, state)
                case .accessoryInline:
                    inline(snapshot, state)
                default:
                    rectangular(snapshot, state)
                }
            } else {
                Label("Add a Pi-hole", systemImage: "shield.slash")
                    .widgetURL(WidgetBridge.manageURL)
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular {
                AccessoryWidgetBackground()
            }
        }
    }

    // MARK: - Circular

    @ViewBuilder
    private func circular(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        if case .paused(let until?) = state, until > entry.date {
            VStack(spacing: 0) {
                Image(systemName: "pause.fill")
                    .font(.caption)
                Text(timerInterval: entry.date...until, countsDown: true)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
            }
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
        } else {
            let percent = snapshot.totals?.percentBlocked ?? 0
            Gauge(value: min(max(percent / 100, 0), 1)) {
                Image(systemName: state.symbol)
            } currentValueLabel: {
                if state == .protected {
                    Text(WidgetFormat.percent(snapshot.totals?.percentBlocked))
                        .monospacedDigit()
                } else {
                    Image(systemName: state.symbol)
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
        }
    }

    // MARK: - Rectangular

    private func rectangular(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: state.symbol)
                    .widgetAccentable()
                Text(snapshot.name)
                    .lineLimit(1)
            }
            .font(.headline)

            StatusLine(state: state)
                .font(.subheadline)
                .foregroundStyle(.primary)

            HStack(spacing: 4) {
                Text(WidgetFormat.compact(snapshot.totals?.blocked))
                    .monospacedDigit()
                Text("blocked today")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
    }

    // MARK: - Inline

    @ViewBuilder
    private func inline(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        if case .paused(let until?) = state, until > entry.date {
            Label {
                Text("Paused \(Text(timerInterval: entry.date...until, countsDown: true))")
            } icon: {
                Image(systemName: state.symbol)
            }
        } else if state == .protected {
            Label("\(WidgetFormat.compact(snapshot.totals?.blocked)) blocked today", systemImage: state.symbol)
        } else {
            Label {
                Text(state.title)
            } icon: {
                Image(systemName: state.symbol)
            }
        }
    }
}
