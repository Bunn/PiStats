//
//  ControlViews.swift
//  PiStats widgets (iOS and macOS)
//
//  Pause buttons first: the status on one side, and a choice of how long to
//  pause on the other. While paused, the countdown and Resume take over.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct PiholeControlWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    static let choices: [PauseDuration] = [.oneMinute, .fiveMinutes, .thirtyMinutes, .oneHour]

    var body: some View {
        if let snapshot = entry.snapshot {
            let state = BlockingState(snapshot, at: entry.date)
            Group {
                if family == .systemSmall {
                    PiholeStatusSummary(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration)
                } else {
                    HStack(spacing: 14) {
                        PiholeStatusSummary(snapshot: snapshot, state: state, pauseDuration: entry.pauseDuration,
                                            showsButton: false)
                            .frame(maxWidth: 130)
                        controls(snapshot, state)
                    }
                }
            }
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
            .statusBackground(state.tint)
        } else {
            NoPiholesView()
        }
    }

    @ViewBuilder
    private func controls(_ snapshot: PiholeWidgetSnapshot, _ state: BlockingState) -> some View {
        switch state {
        case .protected:
            VStack(alignment: .leading, spacing: 6) {
                Text("Pause blocking for")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow {
                        pauseButton(Self.choices[0], snapshot)
                        pauseButton(Self.choices[1], snapshot)
                    }
                    GridRow {
                        pauseButton(Self.choices[2], snapshot)
                        pauseButton(Self.choices[3], snapshot)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .paused(let until):
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                if let until, until > entry.date {
                    Text(timerInterval: entry.date...until, countsDown: true)
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Palette.paused)
                    Text("until blocking resumes")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Palette.paused)
                        .widgetAccentable()
                    Text("Paused until you resume")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let button = BlockingButton(snapshot: snapshot, state: state, duration: entry.pauseDuration) {
                    button
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        default:
            VStack(spacing: 6) {
                Image(systemName: state.symbol)
                    .font(.system(size: 26))
                    .foregroundStyle(state.tint)
                    .widgetAccentable()
                Text(state.title)
                    .font(.caption.weight(.semibold))
                UpdatedLabel(date: snapshot.lastUpdated, isReachable: snapshot.isReachable)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func pauseButton(_ duration: PauseDuration, _ snapshot: PiholeWidgetSnapshot) -> some View {
        Button(intent: SetPiholeBlockingIntent(piholeID: snapshot.id, enable: false, pauseSeconds: duration.seconds)) {
            VStack(spacing: 1) {
                Image(systemName: "pause.fill")
                    .font(.caption2.weight(.bold))
                Text(duration.shortLabel ?? "∞")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(Palette.paused)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(TintedFill(tint: Palette.paused, opacity: 0.16)))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .widgetAccentable()
        }
        .buttonStyle(.plain)
        .invalidatableContent()
    }
}
