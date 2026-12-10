//
//  TopListViews.swift
//  PiStats widgets (iOS and macOS)
//
//  A ranking you choose: top blocked or allowed domains, or the busiest and
//  most-blocked clients, with bars to compare them at a glance.
//

import PiStatsCore
import SwiftUI
import WidgetKit

struct TopListWidgetView: View {
    let entry: PiholeEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            let kind = entry.listKind
            let isLarge = family == .systemLarge
            let isSmall = family == .systemSmall
            VStack(alignment: .leading, spacing: isLarge ? 10 : 7) {
                HStack(spacing: 6) {
                    Image(systemName: kind.symbol)
                        .font(.system(size: isLarge ? 15 : 13, weight: .semibold))
                        .foregroundStyle(kind.tint)
                        .widgetAccentable()
                    Text(kind.title)
                        .font(isLarge ? .headline : .system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if !isSmall {
                        Text(snapshot.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                RankedList(items: kind.items(in: snapshot),
                           tint: kind.tint,
                           limit: isLarge ? 10 : 4,
                           rowHeight: isLarge ? 26 : 25,
                           showsRank: isLarge)

                Spacer(minLength: 0)

                if isLarge {
                    UpdatedLabel(date: snapshot.lastUpdated, isReachable: snapshot.isReachable)
                }
            }
            .widgetURL(WidgetBridge.detailURL(for: snapshot.id))
            .statusBackground(kind.tint)
        } else {
            NoPiholesView()
        }
    }
}
