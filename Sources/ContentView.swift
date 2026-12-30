import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var store: CardStore
    @State private var showingAdd = false
    @State private var showingScanner = false
    @State private var searchText = ""
    @State private var showingImporter = false
    @State private var importMessage: String?

    private var filtered: [LoyaltyCard] {
        let sorted = store.cards.sorted {
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            return $0.storeName.localizedCaseInsensitiveCompare($1.storeName) == .orderedAscending
        }
        guard !searchText.isEmpty else { return sorted }
        return sorted.filter {
            $0.storeName.localizedCaseInsensitiveContains(searchText) ||
            $0.cardName.localizedCaseInsensitiveContains(searchText) ||
            $0.number.contains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.cards.isEmpty {
                    ContentUnavailableView {
                        Label("还没有会员卡", systemImage: "creditcard")
                    } description: {
                        Text("点右下角扫码，把超市会员卡加进来。\n所有卡号只保存在这台手机上，不联网。")
                    }
                } else {
                    List(filtered) { card in
                        NavigationLink {
                            CardDetailView(cardID: card.id)
                        } label: {
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(hex: card.colorHex))
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        Text(String(card.storeName.prefix(1)))
                                            .font(.headline)
                                            .foregroundStyle(.white)
                                    }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(card.storeName).font(.headline)
                                    Text(card.cardName.isEmpty ? card.number : "\(card.cardName) · \(card.number)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if card.isFavorite {
                                    Image(systemName: "star.fill").foregroundStyle(.yellow)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.delete(card)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                            Button {
                                store.toggleFavorite(card)
                            } label: {
                                Label(card.isFavorite ? "取消收藏" : "收藏", systemImage: "star")
                            }
                            .tint(.orange)
                        }
                    }
                    .searchable(text: $searchText, prompt: "搜索商店或卡号")
                }
            }
            .navigationTitle("会员卡包")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        if let url = store.exportFileURL() {
                            ShareLink(item: url) {
                                Label("导出备份", systemImage: "square.and.arrow.up")
                            }
                        }
                        Button {
                            showingImporter = true
                        } label: {
                            Label("导入备份", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Button {
                    showingScanner = true
                } label: {
                    Label("扫码添加", systemImage: "barcode.viewfinder")
                        .font(.headline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(radius: 6, y: 3)
                }
                .padding(20)
            }
            .sheet(isPresented: $showingAdd, onDismiss: { scannedValue = nil }) {
                AddCardView(scannedNumber: scannedValue?.0, scannedKind: scannedValue?.1)
            }
            .fullScreenCover(isPresented: $showingScanner) {
                ScannerView { value, kind in
                    showingScanner = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        scannedValue = (value, kind)
                        showingAdd = true
                    }
                } onCancel: {
                    showingScanner = false
                }
                .ignoresSafeArea()
            }
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    let added = store.importBackup(from: url)
                    importMessage = added > 0 ? "已导入 \(added) 张卡" : "没有新的卡可导入"
                }
            }
            .alert("导入备份", isPresented: Binding(
                get: { importMessage != nil },
                set: { if !$0 { importMessage = nil } }
            )) {
                Button("好", role: .cancel) { importMessage = nil }
            } message: {
                Text(importMessage ?? "")
            }
        }
    }

    // 扫码结果暂存，供 AddCardView 读取
    @State private var scannedValue: (String, BarcodeKind)?
}
