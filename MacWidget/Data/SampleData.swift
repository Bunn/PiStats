//
//  SampleData.swift
//  PiStatsMacWidget
//
//  Realistic data for the widget gallery, placeholders and Xcode previews.
//

import Foundation
import PiStatsCore

enum SampleData {
    static let homeID = UUID(uuidString: "6F1C6A4E-1F43-4C59-9E4E-2B2A0B3F6A01")!
    static let officeID = UUID(uuidString: "6F1C6A4E-1F43-4C59-9E4E-2B2A0B3F6A02")!
    static let cabinID = UUID(uuidString: "6F1C6A4E-1F43-4C59-9E4E-2B2A0B3F6A03")!

    /// A believable day: quiet at night, busy in the evening.
    static func history(scale: Double = 1, seed: Int = 1) -> [PiholeWidgetSnapshot.HistoryPoint] {
        let end = Calendar.current.dateInterval(of: .hour, for: .now)?.end ?? .now
        return (0..<144).map { index in
            let timestamp = end.addingTimeInterval(TimeInterval((index - 144) * 600))
            let hour = Double(Calendar.current.component(.hour, from: timestamp))
            let daily = 0.25 + 0.75 * max(0, sin((hour - 6) / 24 * 2 * .pi)) + (hour >= 18 ? 0.35 : 0)
            let jitter = 0.85 + 0.3 * Double((index * 37 + seed * 11) % 17) / 17
            let total = 90 * daily * jitter * scale
            let blockedShare = 0.18 + 0.12 * Double((index * 13 + seed) % 7) / 7
            return .init(timestamp: timestamp,
                         blocked: Int(total * blockedShare),
                         forwarded: Int(total * (1 - blockedShare)))
        }
    }

    static let home = PiholeWidgetSnapshot(
        id: homeID,
        name: "Home",
        address: "192.168.1.2",
        status: .enabled,
        totals: .init(queries: 48_213, blocked: 11_472, percentBlocked: 23.8,
                      domainsOnList: 162_384, forwarded: 33_904, uniqueDomains: 2_918),
        history: history(),
        topBlockedDomains: [
            .init(name: "app-measurement.com", count: 2_431),
            .init(name: "ads.doubleclick.net", count: 1_877),
            .init(name: "telemetry.example-tv.com", count: 1_204),
            .init(name: "graph.facebook.com", count: 938),
            .init(name: "analytics.tiktok.com", count: 702),
            .init(name: "sdk.iad-01.braze.com", count: 455),
            .init(name: "pagead2.googlesyndication.com", count: 391),
            .init(name: "metrics.icloud.com", count: 288),
            .init(name: "browser.sentry-cdn.com", count: 164),
            .init(name: "settings.crashlytics.com", count: 97),
        ],
        topPermittedDomains: [
            .init(name: "api.apple-cloudkit.com", count: 3_812),
            .init(name: "www.youtube.com", count: 2_904),
            .init(name: "github.com", count: 1_633),
            .init(name: "time.apple.com", count: 1_201),
            .init(name: "fonts.gstatic.com", count: 840),
            .init(name: "wikipedia.org", count: 602),
        ],
        topClients: [
            .init(name: "MacBook Pro", count: 14_820),
            .init(name: "Living Room TV", count: 9_312),
            .init(name: "iPhone", count: 7_544),
            .init(name: "iPad", count: 4_101),
            .init(name: "192.168.1.48", count: 2_270),
            .init(name: "HomePod", count: 1_388),
        ],
        topBlockedClients: [
            .init(name: "Living Room TV", count: 4_903),
            .init(name: "iPhone", count: 2_640),
            .init(name: "MacBook Pro", count: 1_802),
            .init(name: "Smart Plug", count: 1_214),
            .init(name: "iPad", count: 733),
        ],
        metrics: .init(temperature: 47.2, load: 0.18, memoryUsed: 0.34, uptime: 12 * 86_400 + 4 * 3_600),
        lastUpdated: .now
    )

    static let office: PiholeWidgetSnapshot = {
        var snapshot = home
        snapshot.id = officeID
        snapshot.name = "Office"
        snapshot.address = "10.0.0.53"
        snapshot.totals = .init(queries: 21_870, blocked: 3_905, percentBlocked: 17.9,
                                domainsOnList: 162_384, forwarded: 17_965, uniqueDomains: 1_204)
        snapshot.history = history(scale: 0.45, seed: 4)
        return snapshot
    }()

    static let cabin: PiholeWidgetSnapshot = {
        var snapshot = home
        snapshot.id = cabinID
        snapshot.name = "Cabin"
        snapshot.address = "192.168.50.2"
        snapshot.status = .disabled
        snapshot.pausedUntil = .now.addingTimeInterval(4 * 60 + 12)
        snapshot.totals = .init(queries: 3_412, blocked: 512, percentBlocked: 15.0,
                                domainsOnList: 98_220, forwarded: 2_900, uniqueDomains: 402)
        snapshot.history = history(scale: 0.12, seed: 7)
        return snapshot
    }()

    static let entry = PiholeEntry(date: .now, snapshot: home)

    static func entry(listKind: TopListKind) -> PiholeEntry {
        var entry = entry
        entry.listKind = listKind
        return entry
    }
    static let fleetEntry = FleetEntry(date: .now, piholes: [home, office, cabin])
}
