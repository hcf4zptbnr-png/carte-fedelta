import SwiftUI
import UIKit

struct CardDetailView: View {
    @EnvironmentObject private var store: CardStore
    @Environment(\.dismiss) private var dismiss
    let cardID: UUID

    @State private var showingEdit = false
    @State private var showingDeleteConfirm = false
    @State private var previousBrightness: CGFloat = UIScreen.main.brightness

    private var card: LoyaltyCard? {
        store.cards.first { $0.id == cardID }
    }

    var body: some View {
        Group {
            if let card {
                ScrollView {
                    VStack(spacing: 20) {
                        VStack(spacing: 10) {
                            StoreLogoView(storeName: card.storeName, domain: card.resolvedDomain,
                                          colorHex: card.colorHex,
                                          width: 120, height: 84, cornerRadius: 18)
                                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                            Text(card.storeName)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            if !card.cardName.isEmpty {
                                Text(card.cardName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            if !card.note.isEmpty {
                                Text(card.note)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Color.white, in: Capsule())
                                    .foregroundStyle(KTheme.ink)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 26)
                        .background(
                            LinearGradient(colors: [Color(hex: card.colorHex),
                                                    Color(hex: card.colorHex).opacity(0.82)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 24))
                        .shadow(color: Color(hex: card.colorHex).opacity(0.35), radius: 12, y: 6)

                        if let image = BarcodeImage.make(number: card.number, kind: card.kind) {
                            Image(uiImage: image)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(maxHeight: card.kind == .qr ? 280 : 170)
                                .padding(20)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 24))
                                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
                        } else {
                            Text("条码生成失败，请检查卡号")
                                .foregroundStyle(.secondary)
                        }

                        Text(spaced(card.number))
                            .font(.system(size: 20, weight: .semibold, design: .monospaced))
                            .foregroundStyle(KTheme.ink)
                            .textSelection(.enabled)

                        Text("结账时把这个条码对准扫描枪即可。屏幕已自动调到最亮。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)


                    }
                    .padding(20)
                }
                .background(KTheme.bg)
                .navigationTitle(card.storeName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                store.toggleFavorite(card)
                            } label: {
                                Label(card.isFavorite ? "取消收藏" : "收藏",
                                      systemImage: card.isFavorite ? "star.slash" : "star")
                            }
                            Button {
                                showingEdit = true
                            } label: {
                                Label("编辑", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                showingDeleteConfirm = true
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showingEdit) {
                    AddCardView(editingCard: card)
                }
                .confirmationDialog("删除这张卡？", isPresented: $showingDeleteConfirm,
                                    titleVisibility: .visible) {
                    Button("删除", role: .destructive) {
                        store.delete(card)
                        dismiss()
                    }
                    Button("取消", role: .cancel) {}
                }
            } else {
                ContentUnavailableView("这张卡已被删除", systemImage: "creditcard")
            }
        }
        .onAppear {
            previousBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1.0
        }
        .onDisappear {
            UIScreen.main.brightness = previousBrightness
        }
    }

    private func spaced(_ number: String) -> String {
        // 每 4 位加空格，方便人工核对/报号
        var result = ""
        for (i, ch) in number.enumerated() {
            if i > 0 && i % 4 == 0 { result += " " }
            result.append(ch)
        }
        return result
    }
}
