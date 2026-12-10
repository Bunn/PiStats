//
//  MacWidgetBundle.swift
//  PiStatsMacWidget
//
//  Desktop and Notification Center widgets for Pi Stats on macOS.
//

import SwiftUI
import WidgetKit

@main
struct MacWidgetBundle: WidgetBundle {
    var body: some Widget {
        PiholeStatusWidget()
        PiholeDashboardWidget()
        AllPiholesWidget()
        TopListWidget()
    }
}
