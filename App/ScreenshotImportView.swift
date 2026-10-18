import PhotosUI
import SwiftUI
import TrialKit

/// 스크린샷 탭: 캡처 방법을 안내하고, 고른 스크린샷을 읽어 등록 화면을 띄운다.
struct ScreenshotImportView: View {
    let onSaved: () -> Void

    @State private var photo: PhotosPickerItem?
    @State private var imported: ImportedDrafts?
    @State private var importFailed = false
    @State private var reading = false
    @State private var showingBackTapGuide = false
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize = 84.0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Image(systemName: "text.viewfinder")
                        .font(.largeTitle)
                        .foregroundStyle(Theme.onTodayPill)
                        .frame(width: iconSize, height: iconSize)
                        .background(Theme.todayPill, in: .circle)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 14) {
                        step(1, "설정 › 내 이름 › 구독을 열어요")
                        step(2, "확인할 구독 화면을 캡처해요")
                        step(3, "아래 버튼으로 그 스크린샷을 골라요")
                    }
                    .padding(18)
                    .cardStyle()

                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(reading ? "읽는 중…" : "사진에서 고르기", systemImage: "photo.on.rectangle")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.prominent)
                    .controlSize(.large)
                    .disabled(reading)

                    Text("웹 결제 화면이나 결제 메일을 캡처해도 날짜와 금액을 찾아 드려요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Button("뒷면 탭으로 등록하는 방법", systemImage: "hand.tap") { showingBackTapGuide = true }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                }
                .padding(20)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .background(AppBackground())
            .navigationTitle("스크린샷")
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task { await read(item) }
            }
            .sheet(item: $imported) { ImportFlowView(drafts: $0.drafts, onSaved: onSaved) }
            .sheet(isPresented: $showingBackTapGuide) { BackTapGuideView() }
            .alert("이미지를 읽지 못했어요", isPresented: $importFailed) {} message: {
                Text("다른 스크린샷을 고르거나 직접 입력해 주세요.")
            }
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: String(number))
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.onTodayPill)
                .frame(minWidth: 26, minHeight: 26)
                .background(Theme.todayPill, in: .circle)
                .accessibilityHidden(true)
            Text(text).font(.body)
        }
    }

    private func read(_ item: PhotosPickerItem) async {
        reading = true
        defer { reading = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw TextRecognizer.Failure.unreadableImage }
            let lines = try await Task.detached { try TextRecognizer.recognize(imageData: data) }.value
            imported = ImportedDrafts(drafts: await Draft.imported(from: lines))
        } catch {
            importFailed = true
        }
    }
}

private struct ImportedDrafts: Identifiable {
    let id = UUID()
    let drafts: [Draft]
}
