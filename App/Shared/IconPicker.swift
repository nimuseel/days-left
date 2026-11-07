import SwiftUI
import DaysLeftKit

/// 서비스 아이콘 고르기: 기호, 이모지·글자, 색. 아무것도 고르지 않으면 앱 아이콘(프리셋 서비스) 또는 분야 기호를 쓴다
struct IconPicker: View {
    let name: String
    @Binding var icon: String?
    @Binding var colorIndex: Int?
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ServiceIcon(name: name, icon: icon, colorIndex: colorIndex, size: 72)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)

                Section("기호") {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(ServiceIconChoice.pickerSymbols, id: \.self) { symbol in
                            let isOn = icon == ServiceIconChoice.symbol(symbol).encoded
                            Button { icon = ServiceIconChoice.symbol(symbol).encoded } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(isOn ? Theme.todayPill.opacity(0.35) : Color.clear,
                                                in: .rect(cornerRadius: Metrics.pillRadius))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)

                Section {
                    // 이모지 키보드로 바꿔 넣거나, 글자 하나를 넣는다. 첫 글자만 쓴다
                    TextField("이모지나 글자 하나", text: $text)
                        .onChange(of: text) { _, new in
                            guard let first = new.first else { return }
                            icon = ServiceIconChoice.text(String(first)).encoded
                            if new.count > 1 { text = String(first) }
                        }
                } header: {
                    Text("이모지·글자")
                }
                .listRowBackground(Theme.card)

                Section("색") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(Theme.monogram.indices, id: \.self) { i in
                            let isOn = colorIndex == i
                            Button { colorIndex = i } label: {
                                Circle()
                                    .fill(Theme.monogram[i])
                                    .frame(width: 32, height: 32)
                                    .overlay {
                                        if isOn { Circle().strokeBorder(Color.primary, lineWidth: 2.5).padding(-4) }
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(Theme.monogramNames[i]))
                            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)

                Section {
                    Button("기본으로 되돌리기") {
                        icon = nil
                        colorIndex = nil
                        text = ""
                    }
                } footer: {
                    Text("기본 아이콘은 서비스 이름으로 정해요. 알려진 서비스는 앱 아이콘을, 그 밖에는 분야 기호를 써요.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("아이콘")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료", systemImage: "checkmark") { dismiss() } }
            }
            .onAppear {
                if case .text(let t) = ServiceIconChoice(encoded: icon) { text = t }
            }
        }
    }
}
