import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    var body: some View {
        TabView {
            CardsTabView()
                .tabItem { Label("会员卡", systemImage: "creditcard") }
            ShoppingListView()
                .tabItem { Label("待购买", systemImage: "cart") }
        }
    }
}

struct CardsTabView: View {
    @EnvironmentObject private var store: CardStore
    @StateObject private var nearby = NearbyStoreFinder()
    @State private var showingAdd = false
    @State private var showingScanner = false
    @State private var searchText = ""
    @State private var showingImporter = false
    @State private var importMessage: String?
    @State private var flyers: [Flyer] = []
    @State private var scannedValue: (String, BarcodeKind)?

    /// 我有卡的商店（关注）对应的本期 volantini，米兰 50km 内
    private var followedFlyers: [Flyer] {
        let myStores = Set(store.cards.map { StoreNameMap.apiName(for: $0.storeName) })
        return flyers.filter { myStores.contains($0.store) }
    }

    private func distance(for card: LoyaltyCard) -> Double {
        let api = StoreNameMap.apiName(for: card.storeName)
        return nearby.nearestByStore[api]?.distance ?? .infinity
    }

    private var sortedCards: [LoyaltyCard] {
        store.cards.sorted {
            let d0 = distance(for: $0), d1 = distance(for: $1)
            if d0 != d1 { return d0 < d1 }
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

    private var nearestCard: LoyaltyCard? {
        guard let first = sortedCards.first, distance(for: first) < 500 else { return nil }
        return first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !followedFlyers.isEmpty {
                        FlyerCirclesRow(flyers: followedFlyers)
                    }

                    if let nearestCard {
                        NavigationLink {
                            CardDetailView(cardID: nearestCard.id)
                        } label: {
                            HStack {
                                Image(systemName: "location.fill")
                                Text("你好像在 \(nearestCard.storeName) 附近，点这里出示会员卡")
                                    .font(.subheadline.bold())
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .padding()
                            .background(Color.purple.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)
                    }

                    Text("\(store.cards.count) 张会员卡")
                        .font(.title3.bold())
                        .padding(.horizontal)

                    if store.cards.isEmpty {
                        ContentUnavailableView {
                            Label("还没有会员卡", systemImage: "creditcard")
                        } description: {
                            Text("点右下角扫码，把超市会员卡加进来。\n卡号只保存在这台手机上，永不上传。")
                        }
                        .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14),
                                            GridItem(.flexible(), spacing: 14)],
                                  spacing: 14) {
                            ForEach(filtered) { card in
                                NavigationLink {
                                    CardDetailView(cardID: card.id)
                                } label: {
                                    CardTile(card: card,
                                             distance: distance(for: card),
                                             flyer: followedFlyers.first {
                                                 $0.store == StoreNameMap.apiName(for: card.storeName)
                                             })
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
                        .padding(.horizontal)
                    }

                    if !flyers.isEmpty {
                        NearbyStoresSection(flyers: flyers)
                    }

                    Text("优惠数据：Radar Volantini – Prezzi in Vista（prezzinvista.it），仅下载优惠，不上传卡号。定位只在本地计算附近商店。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                        .padding(.top, 8)
                }
                .padding(.vertical)
            }
            .navigationTitle("会员卡包")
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
            .task {
                nearby.refresh(storeNames: store.cards.map {
                    StoreNameMap.apiName(for: $0.storeName)
                })
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                let loc = nearby.currentLocation
                if let fetched = try? await OffersAPI.fetchFlyers(
                    latitude: loc?.coordinate.latitude,
                    longitude: loc?.coordinate.longitude) {
                    flyers = fetched
                }
            }
            .refreshable {
                nearby.refresh(storeNames: store.cards.map {
                    StoreNameMap.apiName(for: $0.storeName)
                })
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                let loc = nearby.currentLocation
                if let fetched = try? await OffersAPI.fetchFlyers(
                    latitude: loc?.coordinate.latitude,
                    longitude: loc?.coordinate.longitude) {
                    flyers = fetched
                }
            }
        }
    }
}

struct CardTile: View {
    let card: LoyaltyCard
    let distance: Double
    let flyer: Flyer?

    var body: some View {
        VStack(spacing: 8) {
            if let logo = flyer?.logoUrl, let url = URL(string: logo) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Text(card.storeName).font(.headline)
                }
                .frame(height: 44)
            } else {
                Text(card.storeName)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(height: 44)
            }

            HStack(spacing: 6) {
                if !card.note.isEmpty {
                    Text(card.note)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.white.opacity(0.9), in: Capsule())
                        .foregroundStyle(.black)
                }
                if let flyer, let offers = flyer.offers, offers > 0 {
                    Text("🏷 \(offers) 优惠")
                        .font(.caption2)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.black.opacity(0.25), in: Capsule())
                }
            }
            .frame(height: 20)

            if distance.isFinite {
                Text(distance < 1000
                     ? "\(Int(distance)) m"
                     : String(format: "%.1f km", distance / 1000))
                    .font(.caption2)
                    .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 10)
        .background(Color(hex: card.colorHex),
                    in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
    }
}
