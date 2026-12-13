import SwiftUI

struct QuickControlsGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // 1. Control Center Tile
                Section {
                    guideStep(
                        number: "1",
                        title: "Откройте Пункт управления",
                        detail: "Свайпните вниз от правого верхнего угла экрана iPhone."
                    )
                    guideStep(
                        number: "2",
                        title: "Нажмите «+» и найдите «Air 6 Pro»",
                        detail: "Выберите «Добавить элемент управления» внизу экрана."
                    )
                    guideStep(
                        number: "3",
                        title: "Поставьте плитку рядом с громкостью",
                        detail: "Доступны «Шумодав Air 6 Pro», «Игровой режим» и «Найти» — переключение в одно касание прямо из шторки."
                    )
                } header: {
                    Text("Пункт управления")
                }

                // 2. Back Tap
                Section {
                    guideStep(
                        number: "1",
                        title: "Настройки → Универсальный доступ",
                        detail: "Откройте «Касание → Коснуться задней панели»."
                    )
                    guideStep(
                        number: "2",
                        title: "Назначьте «Сменить шумодав»",
                        detail: "Выберите двойное или тройное касание спинки iPhone — режимы переключаются, не доставая телефон из кармана."
                    )
                } header: {
                    Text("Касание задней панели iPhone")
                }

                // 3. Home & Lock Screen Widgets
                Section {
                    guideStep(
                        number: "1",
                        title: "Виджет на рабочем столе",
                        detail: "Добавьте виджет «Air 6 Pro» с тремя кольцами заряда и кнопками режимов шумоподавления."
                    )
                    guideStep(
                        number: "2",
                        title: "Экран блокировки",
                        detail: "Нажмите «Блокировка» на главном экране или включите авто-запуск в Настройках."
                    )
                } header: {
                    Text("Виджеты и экран блокировки")
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Быстрый доступ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func guideStep(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor, in: Circle())
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
