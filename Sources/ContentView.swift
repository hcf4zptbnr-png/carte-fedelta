import SwiftUI
import UniformTypeIdentifiers
import CoreLocation
import MapKit

/// Klarna 风主题：纯白底、黑白灰 + 品牌色
enum KTheme {
    static let bg = Color.white
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let gray = Color(red: 0.45, green: 0.45, blue: 0.47)
    static let searchBg = Color(red: 0.95, green: 0.95, blue: 0.96)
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
    @StateObject private var sorter = LocationSorter()

    private var sortedCards: [LoyaltyCard] {
        store.cards.sorted { a, b in
            // 离最近门店越近排越前；查不到距离的排后面
            let da = sorter.distance(forStore: a.storeName)
            let db = sorter.distance(forStore: b.storeName)
            if let da, let db, da != db { return da < db }
            if da != nil, db == nil { return true }
            if da == nil, db != nil { return false }
            if a.isFavorite != b.isFavorite { return a.isFavorite }
            return a.storeName.localizedCaseInsensitiveCompare(b.storeName) == .orderedAscending
        }
    }

    private var filtered: [LoyaltyCard] {
        guard !searchText.isEmpty else { return sortedCards }
        return sortedCards.filter {
            $0.storeName.localizedCaseInsensitiveContains(searchText) ||
            $0.cardName.localizedCaseInsensitiveContains(searchText) ||
            $0.note.localizedCaseInsensitiveContains(searchText) ||
            $0.number.contains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Klarna 式大标题 + 右上操作
                    HStack(alignment: .center) {
                        Text("Carte fedeltà")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(KTheme.ink)
                        Spacer()
                        Menu {
                            Button {
                                showingScanner = true
                            } label: {
                                Label("扫码添加", systemImage: "barcode.viewfinder")
                            }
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
                            Image(systemName: "ellipsis")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(KTheme.ink)
                                .frame(width: 36, height: 36)
                        }
                        Button {
                            showingAdd = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(KTheme.ink)
                                .frame(width: 36, height: 36)
                        }
                    }

                    // 浅灰圆角搜索框
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(KTheme.gray)
                        TextField("Cerca", text: $searchText)
                            .font(.system(size: 16))
                            .autocorrectionDisabled()
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(KTheme.gray.opacity(0.6))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(KTheme.searchBg, in: RoundedRectangle(cornerRadius: 12))

                    if store.cards.isEmpty {
                        VStack(spacing: 14) {
                            Image(systemName: "creditcard")
                                .font(.system(size: 44, weight: .light))
                                .foregroundStyle(KTheme.gray)
                            Text("还没有会员卡")
                                .font(.headline)
                                .foregroundStyle(KTheme.ink)
                            Text("把超市会员卡加进来，结账时点开出示条码。\n卡号只保存在这台手机上，永不上传。")
                                .font(.subheadline)
                                .foregroundStyle(KTheme.gray)
                                .multilineTextAlignment(.center)
                            Button {
                                showingScanner = true
                            } label: {
                                Label("扫码添加", systemImage: "barcode.viewfinder")
                                    .font(.headline)
                                    .padding(.horizontal, 22).padding(.vertical, 13)
                                    .background(KTheme.ink, in: Capsule())
                                    .foregroundStyle(.white)
                            }
                            .padding(.top, 6)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 64)
                    } else if filtered.isEmpty {
                        Text("没有找到「\(searchText)」")
                            .font(.subheadline)
                            .foregroundStyle(KTheme.gray)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 48)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14),
                                            GridItem(.flexible(), spacing: 14)],
                                  spacing: 14) {
                            ForEach(filtered) { card in
                                NavigationLink {
                                    CardDetailView(cardID: card.id)
                                } label: {
                                    BrandCardView(storeName: card.storeName,
                                                  domain: card.resolvedDomain,
                                                  colorHex: card.colorHex,
                                                  note: card.note,
                                                  isFavorite: card.isFavorite)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        store.toggleFavorite(card)
                                    } label: {
                                        Label(card.isFavorite ? "取消收藏" : "收藏",
                                              systemImage: "star")
                                    }
                                    Button(role: .destructive) {
                                        store.delete(card)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(KTheme.bg)
            .task {
                LogoStore.shared.refreshLogos(for: store.cards)
                sorter.start(storeNames: store.cards.map(\.storeName))
            }
            .onChange(of: store.cards.count) { _, _ in
                sorter.start(storeNames: store.cards.map(\.storeName))
            }
            .navigationBarHidden(true)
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


/// 定位排序：请求 when-in-use 权限，拿到位置后按每张卡公司名查最近门店距离。
/// 位置只在本机使用、不上传；未授权/失败时距离为空，首页保持原排序。
@MainActor
final class LocationSorter: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var distances: [String: Double] = [:]
    private let manager = CLLocationManager()
    private var storeNames: [String] = []
    private var searching = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func distance(forStore name: String) -> Double? { distances[name] }

    func start(storeNames names: [String]) {
        storeNames = Array(Set(names)).filter { !$0.isEmpty }
        guard !storeNames.isEmpty else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break // 未授权：保持原排序，不打扰
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = manager.authorizationStatus
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in await searchDistances(from: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didFailWithError error: Error) {
        // 定位失败：保持原排序
    }

    private func searchDistances(from location: CLLocation) async {
        guard !searching else { return }
        searching = true
        defer { searching = false }
        let names = storeNames
        var result: [String: Double] = [:]
        await withTaskGroup(of: (String, Double?).self) { group in
            for name in names {
                group.addTask {
                    (name, await Self.nearestDistance(storeName: name, from: location))
                }
            }
            for await (name, distance) in group {
                if let distance { result[name] = distance }
            }
        }
        if !result.isEmpty { distances = result }
    }

    nonisolated private static func nearestDistance(storeName: String,
                                                    from location: CLLocation) async -> Double? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = storeName
        request.region = MKCoordinateRegion(
            center: location.coordinate,
            latitudinalMeters: 100_000,
            longitudinalMeters: 100_000)
        guard let response = try? await MKLocalSearch(request: request).start() else {
            return nil
        }
        return response.mapItems
            .map { $0.placemark.location?.distance(from: location) ?? .infinity }
            .filter { $0 <= 50_000 }
            .min()
    }
}
