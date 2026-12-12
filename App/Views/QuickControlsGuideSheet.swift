import SwiftUI

struct QuickControlsGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Honest Apple platform explanation
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Про удержание ползунка громкости", systemImage: "info.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.blue)

                        Text("Удержание системного ползунка громкости в Пункте управления iOS Apple жёстко закрыла приватным API — оно работает только с чипами AirPods и Beats. Сторонние приложения не могут встроиться внутрь самого ползунка.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text("Зато iOS даёт три официальных быстрых способа, которые уже встроены в это приложение и работают в одно касание:")
                            .font(.subheadline.weight(.medium))
                            .padding(.top, 2)
                    }
                    .padding(.vertical, 4)
                }

                // Method 1: Control Center Tile right beside Volume Slider!
                Section {
                    guideStep(
                        number: "1",
                        title: "Откройте Пункт управления (шторку)",
                        detail: "Свайпните вниз от правого верхнего угла экрана iPhone."
                    )
                    guideStep(
                        number: "2",
                        title: "Нажмите «+» в левом верхнем углу",
                        detail: "Внизу выберите «Добавить элемент управления» и введите в поиске «Air 6 Pro»."
                    )
                    guideStep(
                        number: "3",
                        title: "Поставьте плитку рядом с громкостью",
                        detail: "Доступны 3 плитки: «Шумодав Air 6 Pro», «Игровой режим» и «Найти Air 6 Pro». Меняйте режимы прямо из шторки за 1 нажатие."
                    )
                } header: {
                    Label("1. Плитки в шторке iOS (как у AirPods)", systemImage: "switch.2")
                }

                // Method 2: Back Tap on iPhone 13 mini!
                Section {
                    guideStep(
                        number: "1",
                        title: "Откройте «Настройки → Универсальный доступ»",
                        detail: "Перейдите в раздел «Касание → Коснуться задней панели»."
                    )
                    guideStep(
                        number: "2",
                        title: "Выберите «Двойное» или «Тройное касание»",
                        detail: "Пролистайте вниз до блока «Быстрые команды» и выберите «Сменить шумодав» (Air 6 Pro)."
                    )
                    guideStep(
                        number: "3",
                        title: "Управляйте вслепую не доставая из кармана",
                        detail: "Два лёгких стука по спинке iPhone 13 mini мгновенно переключают Шумодав ↔ Прозрачность ↔ Выкл."
                    )
                } header: {
                    Label("2. Касание задней панели iPhone 13 mini", systemImage: "hand.tap.fill")
                }

                // Method 3: Interactive Home Screen Widget & Lock Screen
                Section {
                    guideStep(
                        number: "1",
                        title: "Интерактивный виджет на рабочем столе",
                        detail: "Добавьте средний виджет «Air 6 Pro» — в нём сразу 3 кольца заряда (L/R/Кейс) и 3 живые кнопки: Шумодав, Выкл, Прозрачность."
                    )
                    guideStep(
                        number: "2",
                        title: "Живой виджет на экране блокировки",
                        detail: "Включите кнопку «Живой виджет» на главном экране — заряд и текущий режим шумодава всегда на виду на стекле экрана блокировки."
                    )
                } header: {
                    Label("3. Виджеты рабочего стола и экрана блокировки", systemImage: "rectangle.stack.fill")
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Шторка и быстрый доступ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Понятно") {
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
