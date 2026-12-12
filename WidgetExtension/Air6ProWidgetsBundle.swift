import WidgetKit
import SwiftUI

@main
struct Air6ProWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BudsBatteryWidget()
        BudsLiveActivityWidget()
        AncDirectControlWidget()
        CycleNoiseControlWidget()
        ToggleGameModeControlWidget()
        FindBudsControlWidget()
    }
}
