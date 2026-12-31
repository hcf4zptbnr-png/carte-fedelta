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
                    VStack(spacing: 22) {
                        // 品牌卡面（和首页一致，放大版）
                        BrandCardView(storeName: card.storeName,
                                      domain: card.resolvedDomain,
                                      colorHex: card.colorHex,
                                      note: card.note,
                                      isFavorite: card.isFavorite)

                        VStack(spacing: 6) {
                            Text(card.storeName)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(KTheme.ink)
                            if !card.cardName.isEmpty {
                                Text(card.cardName)
                                    .font(.subheadline)
                                    .foregroundStyle(KTheme.gray)
                            }
                        }

                        // 大条形码
                        VStack(spacing: 16) {
                            if let image = BarcodeImage.make(number: card.number, kind: card.kind) {
                                Image(uiImage: image)
                                    .resizable()
                                    .interpolation(.none)
                                    .scaledToFit()
                                    .frame(maxHeight: card.kind == .qr ? 280 : 170)
                            } else {
                                Text("条码生成失败，请检查卡号")
                                    .foregroundStyle(.secondary)
                            }
                            Text(spaced(card.number))
                                .font(.system(size: 20, weight: .semibold, design: .monospaced))
                                .foregroundStyle(KTheme.ink)
                                .textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.black.opacity(0.05), lineWidth: 1))
                        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)

                        Text("结账时把这个条码对准扫描枪即可。屏幕已自动调到最亮。")
                            .font(.caption)
                            .foregroundStyle(KTheme.gray)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .background(Color.white)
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
                                .foregroundStyle(KTheme.ink)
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
        var result = ""
        for (i, ch) in number.enumerated() {
            if i > 0 && i % 4 == 0 { result += " " }
            result.append(ch)
        }
        return result
    }
}
