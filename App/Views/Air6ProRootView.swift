import SwiftUI
import BudsCore

struct Air6ProRootView: View {
    @Bindable var viewModel: Air6ProViewModel
    @Namespace private var morphNamespace

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            Tab("Наушники", systemImage: "earbuds", value: Air6ProTab.home) {
                BudsHomeView(viewModel: viewModel)
            }

            Tab("Звук", systemImage: "waveform", value: Air6ProTab.audio) {
                AudioTabView(viewModel: viewModel)
            }

            Tab("Жесты", systemImage: "hand.tap", value: Air6ProTab.gestures) {
                GesturesTabView(viewModel: viewModel)
            }
        }
        .environment(\.sheetMorphNamespace, morphNamespace)
        .adaptiveTabBarMinimize()
        .adaptiveBudsBottomAccessory(isEnabled: viewModel.state.isFindingBuds) {
            BudsBottomAccessoryView(
                isFindingBuds: viewModel.state.isFindingBuds,
                remainingSeconds: viewModel.findSecondsRemaining,
                noiseMode: viewModel.state.noiseMode,
                ancLevel: viewModel.state.ancLevel,
                onTap: { viewModel.isFindSheetPresented = true },
                onStopFind: { viewModel.setFindBuds(false) }
            )
        }
        .sheet(isPresented: $viewModel.isScannerPresented) {
            DeviceScannerSheet(viewModel: viewModel)
                .adaptiveSheetChrome(detents: [.medium, .large])
                .adaptiveZoomSheetTransition(sourceID: "scanner-sheet", in: morphNamespace)
        }
        .sheet(isPresented: $viewModel.isFindSheetPresented) {
            FindBudsSheet(viewModel: viewModel)
                .adaptiveSheetChrome(detents: [.medium, .large])
                .adaptiveZoomSheetTransition(sourceID: "find-sheet", in: morphNamespace)
        }
        .sheet(isPresented: $viewModel.isSettingsPresented) {
            SettingsDiagnosticsSheet(viewModel: viewModel)
                .adaptiveSheetChrome(detents: [.large])
                .adaptiveZoomSheetTransition(sourceID: "settings-sheet", in: morphNamespace)
        }
        .sheet(isPresented: $viewModel.isQuickControlsGuidePresented) {
            QuickControlsGuideSheet()
                .adaptiveSheetChrome(detents: [.large])
                .adaptiveZoomSheetTransition(sourceID: "guide-sheet", in: morphNamespace)
        }
        .alert("Поиск iPhone", isPresented: $viewModel.state.findPhoneAlertActive) {
            Button("Отключить", role: .cancel) {
                viewModel.state.findPhoneAlertActive = false
            }
        } message: {
            Text("Наушники Realme Buds Air 6 Pro отправили сигнал поиска телефона.")
        }
    }
}
