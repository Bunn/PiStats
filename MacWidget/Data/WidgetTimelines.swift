//
//  WidgetTimelines.swift
//  PiStatsMacWidget
//

import Foundation
import PiStatsCore
import WidgetKit

// MARK: - Entries

struct PiholeEntry: TimelineEntry {
    let date: Date
    /// `nil` when no Pi-hole is configured in Pi Stats yet.
    let snapshot: PiholeWidgetSnapshot?
    var pauseDuration: PauseDuration = .fiveMinutes
    var listKind: TopListKind = .blockedDomains
    var temperatureScale: Int = 0

    func at(_ date: Date) -> PiholeEntry {
        var copy = PiholeEntry(date: date, snapshot: snapshot)
        copy.pauseDuration = pauseDuration
        copy.listKind = listKind
        copy.temperatureScale = temperatureScale
        return copy
    }
}

struct FleetEntry: TimelineEntry {
    let date: Date
    let piholes: [PiholeWidgetSnapshot]
    var pauseDuration: PauseDuration = .fiveMinutes

    func at(_ date: Date) -> FleetEntry {
        FleetEntry(date: date, piholes: piholes, pauseDuration: pauseDuration)
    }
}

// MARK: - Scheduling

private enum Schedule {
    static let regularRefresh: TimeInterval = 15 * 60

    /// One entry now, plus one the moment each known pause ends so the widget
    /// flips to "Resuming…" exactly on time and then reloads for fresh state.
    static func timeline<Entry: TimelineEntry>(_ entry: Entry,
                                               pauses: [PiholeWidgetSnapshot],
                                               at: (Date) -> Entry) -> Timeline<Entry> {
        let now = Date.now
        let pauseEnds = pauses.compactMap { $0.activePause(at: now) }.sorted()
        let entries = [entry] + pauseEnds.map(at)

        var next = now.addingTimeInterval(regularRefresh)
        if let firstEnd = pauseEnds.first {
            next = min(next, firstEnd.addingTimeInterval(20))
        }
        return Timeline(entries: entries, policy: .after(next))
    }
}

private func selectSnapshot(_ id: UUID?, in piholes: [PiholeWidgetSnapshot]) -> PiholeWidgetSnapshot? {
    if let id, let match = piholes.first(where: { $0.id == id }) { return match }
    return piholes.first
}

// MARK: - Single Pi-hole

struct PiholeProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PiholeEntry {
        SampleData.entry
    }

    func snapshot(for configuration: PiholeWidgetConfiguration, in context: Context) async -> PiholeEntry {
        if context.isPreview { return SampleData.entry }
        return await makeEntry(for: configuration, includeDetails: context.family != .systemSmall)
    }

    func timeline(for configuration: PiholeWidgetConfiguration, in context: Context) async -> Timeline<PiholeEntry> {
        let entry = await makeEntry(for: configuration, includeDetails: context.family != .systemSmall)
        return Schedule.timeline(entry, pauses: entry.snapshot.map { [$0] } ?? [], at: entry.at)
    }

    private func makeEntry(for configuration: PiholeWidgetConfiguration, includeDetails: Bool) async -> PiholeEntry {
        let selectedID = configuration.pihole?.id
        let result = await WidgetDataSource.load(liveRefresh: { piholes in
            selectSnapshot(selectedID, in: piholes).map { [$0.id] } ?? []
        }, includeDetails: includeDetails)

        var entry = PiholeEntry(date: .now, snapshot: selectSnapshot(selectedID, in: result.piholes))
        entry.pauseDuration = configuration.pauseDuration
        entry.temperatureScale = result.temperatureScale
        return entry
    }
}

// MARK: - Top lists

struct TopListProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PiholeEntry {
        SampleData.entry
    }

    func snapshot(for configuration: TopListConfiguration, in context: Context) async -> PiholeEntry {
        if context.isPreview {
            var entry = SampleData.entry
            entry.listKind = configuration.list
            return entry
        }
        return await makeEntry(for: configuration)
    }

    func timeline(for configuration: TopListConfiguration, in context: Context) async -> Timeline<PiholeEntry> {
        let entry = await makeEntry(for: configuration)
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60)))
    }

    private func makeEntry(for configuration: TopListConfiguration) async -> PiholeEntry {
        let selectedID = configuration.pihole?.id
        let result = await WidgetDataSource.load(liveRefresh: { piholes in
            selectSnapshot(selectedID, in: piholes).map { [$0.id] } ?? []
        })

        var entry = PiholeEntry(date: .now, snapshot: selectSnapshot(selectedID, in: result.piholes))
        entry.listKind = configuration.list
        return entry
    }
}

// MARK: - All Pi-holes

struct FleetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FleetEntry {
        SampleData.fleetEntry
    }

    func snapshot(for configuration: AllPiholesConfiguration, in context: Context) async -> FleetEntry {
        if context.isPreview { return SampleData.fleetEntry }
        return await makeEntry(for: configuration, includeDetails: context.family == .systemLarge)
    }

    func timeline(for configuration: AllPiholesConfiguration, in context: Context) async -> Timeline<FleetEntry> {
        let entry = await makeEntry(for: configuration, includeDetails: context.family == .systemLarge)
        return Schedule.timeline(entry, pauses: entry.piholes, at: entry.at)
    }

    private func makeEntry(for configuration: AllPiholesConfiguration, includeDetails: Bool) async -> FleetEntry {
        let result = await WidgetDataSource.load(liveRefresh: { $0.map(\.id) }, includeDetails: includeDetails)
        return FleetEntry(date: .now, piholes: result.piholes, pauseDuration: configuration.pauseDuration)
    }
}
