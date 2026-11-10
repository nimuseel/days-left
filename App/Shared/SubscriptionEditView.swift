import SwiftData
import SwiftUI
import DaysLeftKit

struct SubscriptionEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State var draft: Draft
    @State private var confirmingDelete = false
    @State private var anchors = AnchorFrames()
    @State private var showingIconPicker = false
    /// 입력 중인 칸. 그 칸을 키보드 위로 올리고, 입력하는 동안 키보드 내리기 버튼을 보인다
    @FocusState private var typing: Field?
    private enum Field { case name, amount, share }
    /// 직접 입력 탭처럼 시트가 아닌 곳에 넣으면 취소 버튼을 숨긴다
    var isEmbedded = false
    /// 공유 확장은 dismiss로 닫히지 않으므로 끝났을 때(저장·취소 모두) 따로 알린다
    var onDone: () -> Void = {}
    /// 저장했을 때만 알린다(저장 후 오늘 탭으로 이동)
    var onSaved: () -> Void = {}
    /// 온보딩에서는 다음 단계에서 이유를 설명한 뒤 묻도록, 저장할 때 알림 권한을 바로 묻지 않는다
    var asksNotificationPermission = true

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
            Form {
                // 입력하는 대로 목록에 보일 카드를 미리 보여 준다
                SubscriptionCard(name: draft.serviceName, kind: draft.kind,
                                 cycle: draft.kind == .renewal ? draft.cycle : nil, store: draft.store,
                                 date: draft.date, price: SubscriptionCard.priceLabel(draft.priceText, share: draft.shareText),
                                 icon: draft.icon, colorIndex: draft.colorIndex, category: draft.category)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                if let note = draft.dateNote {
                    Section {
                        Label {
                            switch note {
                            case .notFound: Text("스크린샷에서 날짜를 찾지 못했어요. 아래에서 날짜를 직접 골라 주세요.")
                            case .checkCandidates: Text("스크린샷에서 찾은 날짜예요. 맞는지 확인해 주세요.")
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.soon)
                        }
                        .font(.subheadline)
                        // 고른 날짜가 이미 맞으면(날짜를 바꿀 일이 없으면) 저장할 수 있게 확인 버튼을 둔다
                        if note == .notFound {
                            Button("이 날짜가 맞아요") { draft.dateNote = nil }
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                Section {
                    TextField("서비스 이름", text: $draft.serviceName)
                        .focused($typing, equals: .name)
                        .submitLabel(.done)
                        .id(Field.name)
                    // 스크린샷에서 서비스명을 확실히 모를 때 화면의 이름 후보를 골라 넣는다
                    let names = draft.nameCandidates.filter { $0 != draft.serviceName }
                    if !names.isEmpty {
                        CandidateChips(items: names, label: { $0 }) { draft.serviceName = $0 }
                    }
                    Button { showingIconPicker = true } label: {
                        LabeledContent("아이콘") {
                            ServiceIcon(name: draft.serviceName, icon: draft.icon, colorIndex: draft.colorIndex,
                                        category: draft.category, size: 30)
                        }
                    }
                    .foregroundStyle(.primary)
                    CategoryPicker(category: $draft.category, guess: Presets.category(for: draft.serviceName))
                    Picker("종류", selection: $draft.kind) {
                        Text("무료 체험").tag(Subscription.Kind.trial)
                        Text("정기 갱신").tag(Subscription.Kind.renewal)
                    }
                    if draft.kind == .renewal {
                        Picker("주기", selection: $draft.cycle) {
                            Text("월간").tag(Subscription.Cycle.monthly)
                            Text("연간").tag(Subscription.Cycle.yearly)
                        }
                    }
                    Picker("결제 경로", selection: $draft.store) {
                        Text("App Store").tag(Subscription.Store.appStore)
                        Text("웹·카드").tag(Subscription.Store.web)
                    }
                } footer: {
                    if !hasName { Text("서비스 이름을 입력하면 저장할 수 있어요.") }
                }
                .listRowBackground(Theme.card)

                Section {
                    DatePicker(draft.kind == .trial ? LocalizedStringKey("유료 전환일") : LocalizedStringKey("갱신일"),
                               selection: $draft.date, displayedComponents: .date)
                        .onChange(of: draft.date) { draft.dateNote = nil }
                    if !draft.dateCandidates.isEmpty {
                        CandidateChips(items: draft.dateCandidates, label: { $0.formatted(date: .abbreviated, time: .omitted) }) {
                            draft.date = $0
                            draft.dateNote = nil
                        }
                    }
                } footer: {
                    let deadline = Subscription.deadline(for: draft.date, store: draft.store).formatted(date: .long, time: .omitted)
                    if draft.store == .appStore {
                        Text("\(deadline)까지 해지하세요. Apple은 종료 24시간 전까지 해지하라고 안내하는데, 화면에는 시각이 나오지 않아 하루 여유를 뒀어요.")
                    } else {
                        Text("\(deadline)까지 해지하세요. 서비스마다 결제 시각이 달라 전날까지 해지하는 게 안전해요.")
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    HStack {
                        // 웹 결제는 다른 통화(US$ 등)로 결제하기도 해서 고를 수 있게 한다
                        Picker("통화", selection: $draft.currency) {
                            ForEach(Price.currencies(), id: \.self) { code in
                                Text(verbatim: "\(code) \(Price.symbol(for: code))")
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize()
                        TextField("금액 (선택)", text: $draft.amountInput)
                            .keyboardType(Price.hasDecimals(draft.currency) ? .decimalPad : .numberPad)
                            // 오른쪽 정렬이면 iOS 26에서 키보드 위에 떠 있는 내리기 버튼이 숫자를 가린다
                            .focused($typing, equals: .amount)
                    }
                    .id(Field.amount)
                    // 숫자만 남기고 통화 규칙대로 자릿수 구분을 넣는다(붙여 넣은 글자도 걸러진다)
                    .onChange(of: draft.amountInput) { _, new in
                        let formatted = Price.formatInput(new, currency: draft.currency)
                        if formatted != new { draft.amountInput = formatted }
                    }
                    .onChange(of: draft.currency) {
                        draft.amountInput = Price.formatInput(draft.amountInput, currency: draft.currency)
                        draft.shareInput = Price.formatInput(draft.shareInput, currency: draft.currency)
                    }
                    if !draft.priceCandidates.isEmpty {
                        CandidateChips(items: draft.priceCandidates, label: { $0 }) { draft.priceText = $0 }
                    }
                    // 내가 결제하고 나눠 낼 때만 쓴다. 금액은 결제일에 빠져나가는 돈, 합계·차트는 내 몫으로 계산한다
                    if !draft.amountInput.isEmpty {
                        HStack {
                            TextField("내 몫 (나눠 낼 때)", text: $draft.shareInput)
                                .keyboardType(Price.hasDecimals(draft.currency) ? .decimalPad : .numberPad)
                                .focused($typing, equals: .share)
                            ForEach(2...4, id: \.self) { people in
                                Button {
                                    draft.shareInput = Price.split(draft.amountInput, by: people, currency: draft.currency)
                                } label: {
                                    Text(verbatim: "÷\(people)").monospacedDigit()
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                                .controlSize(.small)
                                .accessibilityLabel(Text("\(people)명이 똑같이 나누기"))
                            }
                        }
                        .id(Field.share)
                        .onChange(of: draft.shareInput) { _, new in
                            let formatted = Price.formatInput(new, currency: draft.currency)
                            if formatted != new { draft.shareInput = formatted }
                        }
                    }
                } header: {
                    Text("금액")
                } footer: {
                    if let receivable = draft.receivableText {
                        Text("돌려받을 돈: \(receivable). 월 합계는 내 몫으로 계산해요.")
                    } else if !draft.amountInput.isEmpty {
                        Text("결제일에 빠져나가는 금액이에요. 내가 결제하고 나눠 내면 내 몫도 넣어 주세요.")
                    }
                }
                .listRowBackground(Theme.card)

                // 밀기 동작에만 있던 기능을 편집 화면에서도 찾을 수 있게 한다
                if let s = draft.existing, !isEmbedded {
                    Section {
                        if s.status != .cancelled {
                            Button("해지하러 가기", systemImage: "arrow.up.forward.app") {
                                openURL(Reminders.cancelLink(for: s))
                                finish()
                            }
                            Button("해지 완료로 표시", systemImage: "checkmark.circle") { change(s) { $0.status = .cancelled } }
                        } else {
                            Button("다시 진행 중으로", systemImage: "arrow.uturn.backward") { change(s) { $0.status = .active } }
                        }
                        if s.status == .kept {
                            Button("알림 다시 켜기", systemImage: "bell") { change(s) { $0.status = .active } }
                        }
                        Button("삭제", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                            .recordAnchor("delete", in: anchors)
                    } footer: {
                        if s.status == .kept {
                            Text("알림에서 '유지할게요'를 눌러 알림을 끈 구독이에요.")
                        } else if s.status != .cancelled, s.store == .web, let hint = Presets.cancelHint(for: s.serviceName) {
                            // 해지 페이지 주소가 없어 검색으로 보내는 서비스는 어디서 해지하는지 짧게 알려 준다
                            Text(verbatim: hint)
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            // 확인 창은 삭제 버튼 자리에서 띄운다(버튼에 붙이면 눌림 표시가 풀리며 칸이 다시 그려질 때 함께 닫힌다)
            .confirmationDialog(Text("'\(draft.serviceName)'을(를) 삭제할까요?"), isPresented: $confirmingDelete,
                                anchor: anchors.frames["delete"]) {
                Button("삭제", role: .destructive) {
                    if let s = draft.existing { change(s) { modelContext.delete($0) } }
                }
            } message: {
                Text("알림도 함께 사라져요.")
            }
            .readableWidth()
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            // Form은 칸이 키보드에 겨우 걸치는 데까지만 올려서, 입력 중인 칸을 가운데로 올린다
            .onChange(of: typing) { _, field in
                guard let field else { return }
                withAnimation { scroll.scrollTo(field, anchor: .center) }
            }
            // iOS 26의 키보드 툴바(.keyboard)는 내용 위에 투명하게 떠서 입력 칸을 가리고 그 아래 터치도 막는다
            // (Apple 포럼 thread 846059·797250). Apple이 권한 대로 입력 중에만 아래쪽 막대로 두어 내용이 그 위로 올라오게 한다
            // 서비스 이름 칸은 키보드의 완료 키로 닫히므로, 완료 키가 없는 금액(숫자 키패드)에만 둔다
            .keyboardDismissBar(isShown: typing == .amount || typing == .share) { typing = nil }
            }
            .navigationTitle(isEmbedded ? LocalizedStringKey("직접 입력")
                             : draft.existing == nil ? LocalizedStringKey("구독 추가") : LocalizedStringKey("구독 편집"))
            .navigationBarTitleDisplayMode(.inline)
            // 목록을 끌어내려도 키보드가 내려간다
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                if !isEmbedded {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소", systemImage: "xmark") { finish() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", systemImage: "checkmark") { Task { await save() } }
                        // 날짜를 못 찾았으면 사용자가 날짜를 고를 때까지 저장하지 않는다
                        .disabled(!hasName || draft.dateNote == .notFound)
                }
            }
            .sheet(isPresented: $showingIconPicker) {
                IconPicker(name: draft.serviceName, icon: $draft.icon, colorIndex: $draft.colorIndex)
            }
            #if DEBUG
            // 화면 확인용: `-editFirst -iconPicker`로 아이콘 고르기까지 연다
            .task { if CommandLine.arguments.contains("-iconPicker") { showingIconPicker = true } }
            #endif
        }
    }

    private var hasName: Bool { !draft.serviceName.trimmingCharacters(in: .whitespaces).isEmpty }

    private func change(_ s: Subscription, _ update: (Subscription) -> Void) {
        update(s)
        try? modelContext.save()
        Task { await Reminders.reschedule(modelContext) }
        finish()
    }

    private func save() async {
        draft.save(in: modelContext)
        try? modelContext.save()
        if asksNotificationPermission { await Reminders.requestAuthorization() }
        await Reminders.reschedule(modelContext)
        onSaved()
        finish()
    }

    private func finish() {
        dismiss()
        onDone()
    }
}

/// OCR에서 찾은 후보. 탭하면 해당 칸을 채운다.
private struct CandidateChips<Item: Hashable>: View {
    let items: [Item]
    let label: (Item) -> String
    let select: (Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("스크린샷에서 찾은 값").font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(items, id: \.self) { item in
                        Button(label(item)) { select(item) }
                            .buttonStyle(.bordered)
                            .accessibilityHint("이 값으로 채웁니다")
                    }
                }
            }
        }
    }
}
