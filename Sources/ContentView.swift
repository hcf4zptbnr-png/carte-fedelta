import SwiftUI
import UniformTypeIdentifiers

/// Klarna 风主题：黑白灰 + 品牌色
enum KTheme {
    static let bg = Color(red: 0.98, green: 0.98, blue: 0.98)
    static let card = Color.white
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let gray = Color(red: 0.45, green: 0.45, blue: 0.47)
    static let lightGray = Color(red: 0.94, green: 0.94, blue: 0.95)
    static let purple = Color(red: 0.45, green: 0.25, blue: 0.85)
}

struct ContentView: View {
    var body: some View {
        CardsTabView()
            .tint(KTheme.ink)
    }
}

struct CardsTabView: View {
    @EnvironmentObject private var store: CardStore
    @State private var showingAdd = false
    @State private var showingScanner = false
    @State private var searchText = ""
    @State private var showingImporter = false
    @State private var importMessage: String?
    @State private var scannedValue: (String, BarcodeKind)?

    private var sortedCards: [LoyaltyCard] {
        store.cards.sorted {
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            return $0.storeName.localizedCaseInsensitiveCompare($1.storeName) == .orderedAscending
        }
    }

    private var filtered: [LoyaltyCard] {
        guard !searchText.isEmpty else { return sortedCards }
        return sortedCards.filter {
            $0.storeName.localizedCaseInsensitiveContains(searchText) ||
            $0.cardName.localizedCaseInsensitiveContains(searchText) ||
            $0.number.contains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(store.cards.count) 张会员卡")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(KTheme.ink)
                        Spacer()
                        Text("Carte fedeltà")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(KTheme.gray)
                    }
                    .padding(.horizontal, 20)

                    if store.cards.isEmpty {
                        ContentUnavailableView {
                            Label("还没有会员卡", systemImage: "creditcard")
                        } description: {
                            Text("点右下角扫码，把超市会员卡加进来。\n卡号只保存在这台手机上，永不上传。")
                        }
                        .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16),
                                            GridItem(.flexible(), spacing: 16)],
                                  spacing: 16) {
                            ForEach(filtered) { card in
                                NavigationLink {
                                    CardDetailView(cardID: card.id)
                                } label: {
                                    CardTile(card: card)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        store.toggleFavorite(card)
                                    } label: {
                                        Label(card.isFavorite ? "取消收藏" : "收藏", systemImage: "star")
                                    }
                                    Button(role: .destructive) {
                                        store.delete(card)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    Text("卡号只保存在这台手机上，不联网、不上传。")
                        .font(.caption2)
                        .foregroundStyle(KTheme.gray.opacity(0.8))
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                }
                .padding(.vertical, 16)
            }
            .background(KTheme.bg)
            .navigationTitle("会员卡本卡")
            .searchable(text: $searchText, prompt: "搜索商店或卡号")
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
                        .background(KTheme.ink, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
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

}

struct CardTile: View {
    let card: LoyaltyCard

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                // 左上白色 logo 圆角块
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white)
                        .frame(width: 52, height: 40)
                    Text(String(card.storeName.prefix(1)))
                        .font(.headline.bold())
                        .foregroundStyle(Color(hex: card.colorHex))
                }
                Spacer()
                if card.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.95))
                }
            }

            Spacer(minLength: 14)

            Text(card.storeName)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(spacing: 6) {
                if !card.note.isEmpty {
                    Text(card.note)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.white, in: Capsule())
                        .foregroundStyle(KTheme.ink)
                        .lineLimit(1)
                }
            }
            .frame(height: 20)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 132)
        .padding(16)
        .background(
            LinearGradient(colors: [Color(hex: card.colorHex),
                                    Color(hex: card.colorHex).opacity(0.82)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: Color(hex: card.colorHex).opacity(0.35), radius: 10, y: 5)
    }
}
