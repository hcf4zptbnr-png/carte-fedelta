import SwiftUI
import UIKit

struct CardDetailView: View {
    @EnvironmentObject private var store: CardStore
    @Environment(\.dismiss) private var dismiss
    let cardID: UUID

    @StateObject private var nearby = NearbyStoreFinder()
    @State private var flyerNearest: NearestStore?
    @State private var loadingLocation = true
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
                        VStack(spacing: 6) {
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


                        storeLocationSection(card: card)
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
        .task(id: cardID) {
            guard let card else { return }
            await loadStoreLocation(for: card)
        }
        .onAppear {
            previousBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1.0
        }
        .onDisappear {
            UIScreen.main.brightness = previousBrightness
        }
    }

    // MARK: - 该商店最近一家店（点开卡才查定位）

    @ViewBuilder
    private func storeLocationSection(card: LoyaltyCard) -> some View {
        let apiName = StoreNameMap.apiName(for: card.storeName)
        let detail = nearby.detailByStore[apiName]
        VStack(alignment: .leading, spacing: 8) {
            Label("最近的 \(card.storeName)", systemImage: "mappin.and.ellipse")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(KTheme.ink)
            if let detail {
                Text(detail.name).font(.subheadline.bold())
                if let address = detail.address {
                    Label(address, systemImage: "mappin")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(spacing: 14) {
                    Label(detail.distance < 1000
                          ? "\(Int(detail.distance)) m"
                          : String(format: "%.1f km", detail.distance / 1000),
                          systemImage: "location")
                    if let hours = flyerNearest?.openingHours {
                        Label(hours, systemImage: "clock")
                    }
                }
                .font(.subheadline).foregroundStyle(.secondary)
                if let url = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(detail.latitude),\(detail.longitude)") {
                    Link(destination: url) {
                        Label("Google Maps 导航", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            .background(KTheme.ink, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(.white)
                    }
                }
            } else if let nearest = flyerNearest {
                Text(nearest.name ?? card.storeName).font(.subheadline.bold())
                if let address = nearest.address {
                    Label(address, systemImage: "mappin")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(spacing: 14) {
                    if let d = nearest.distanceKm {
                        Label(String(format: "%.1f km", d), systemImage: "location")
                    }
                    if let hours = nearest.openingHours {
                        Label(hours, systemImage: "clock")
                    }
                }
                .font(.subheadline).foregroundStyle(.secondary)
                if let lat = nearest.latitude, let lng = nearest.longitude,
                   let url = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lng)") {
                    Link(destination: url) {
                        Label("Google Maps 导航", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            .background(KTheme.ink, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(.white)
                    }
                }
            } else if nearby.authorizationDenied {
                Text("定位未开启，无法显示附近门店。在系统设置里允许定位后，重新打开这张卡即可。")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else if loadingLocation {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在查找附近门店…").font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("50km 内没找到 \(card.storeName) 门店。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(KTheme.lightGray,
                    in: RoundedRectangle(cornerRadius: 20))
    }

    private func loadStoreLocation(for card: LoyaltyCard) async {
        let apiName = StoreNameMap.apiName(for: card.storeName)
        loadingLocation = true
        nearby.refresh(storeNames: [apiName])
        // 等定位（最多约 4 秒），再用坐标查该店营业时间等信息
        for _ in 0..<8 where nearby.currentLocation == nil && !nearby.authorizationDenied {
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        let loc = nearby.currentLocation
        if let flyers = try? await OffersAPI.fetchFlyers(
            latitude: loc?.coordinate.latitude,
            longitude: loc?.coordinate.longitude) {
            flyerNearest = flyers.first { $0.store == apiName }?.nearestStore
        }
        // 给 MapKit 搜索留一点时间再结束加载状态
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        loadingLocation = false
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
