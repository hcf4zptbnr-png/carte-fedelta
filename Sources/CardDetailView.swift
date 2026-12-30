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
                        VStack(spacing: 4) {
                            Text(card.storeName)
                                .font(.title2.bold())
                            if !card.cardName.isEmpty {
                                Text(card.cardName)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(Color(hex: card.colorHex).opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 16))

                        if let image = BarcodeImage.make(number: card.number, kind: card.kind) {
                            Image(uiImage: image)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(maxHeight: card.kind == .qr ? 280 : 170)
                                .padding(16)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.secondary.opacity(0.3))
                                }
                        } else {
                            Text("条码生成失败，请检查卡号")
                                .foregroundStyle(.secondary)
                        }

                        Text(spaced(card.number))
                            .font(.system(.title3, design: .monospaced))
                            .textSelection(.enabled)

                        Text("结账时把这个条码对准扫描枪即可。屏幕已自动调到最亮。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)

                        if !card.note.isEmpty {
                            Text(card.note)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                }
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
