import SwiftUI

/// 顶部圆圈：关注商店的新优惠，未看紫圈、看过灰圈
struct FlyerCirclesRow: View {
    let flyers: [Flyer]
    @EnvironmentObject private var seen: SeenFlyersStore

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                ForEach(flyers) { flyer in
                    NavigationLink {
                        StoreOffersView(flyer: flyer)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 72, height: 72)
                                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                                Circle()
                                    .stroke(seen.isSeen(flyer) ? Color.gray.opacity(0.35) : KTheme.purple,
                                            lineWidth: seen.isSeen(flyer) ? 2 : 3.5)
                                    .frame(width: 72, height: 72)
                                if let logo = flyer.logoUrl, let url = URL(string: logo) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().scaledToFit()
                                    } placeholder: {
                                        Text(String(flyer.store.prefix(1)))
                                            .font(.title2.bold())
                                    }
                                    .frame(width: 54, height: 54)
                                    .clipShape(Circle())
                                } else {
                                    Text(String(flyer.store.prefix(1)))
                                        .font(.title2.bold())
                                }
                            }
                            Text(flyer.store)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(KTheme.ink)
                                .lineLimit(1)
                                .frame(width: 76)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
        }
    }
}

struct StoreOffersView: View {
    let flyer: Flyer
    @EnvironmentObject private var seen: SeenFlyersStore
    @EnvironmentObject private var shopping: ShoppingListStore
    @State private var offers: [Offer] = []
    @State private var loading = true
    @State private var errorText: String?
    @State private var query = ""
    @State private var page = 1

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(flyer.store) 本期优惠")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(KTheme.ink)
                    if let from = flyer.validFrom, let until = flyer.validUntil {
                        Text("有效期 \(from) 至 \(until)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let nearest = flyer.nearestStore {
                        Text("米兰附近门店：\(nearest.name ?? flyer.store) \(nearest.address ?? "")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Link("Offerte da Radar Volantini – Prezzi in Vista",
                         destination: URL(string: "https://www.prezzinvista.it/")!)
                        .font(.caption2)
                }
            }

            if loading && offers.isEmpty {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else if let errorText {
                Text(errorText).foregroundStyle(.secondary)
            } else if offers.isEmpty {
                Text("没找到优惠，换个关键词试试").foregroundStyle(.secondary)
            }

            ForEach(offers) { offer in
                OfferRow(offer: offer)
            }

            if !offers.isEmpty {
                Button("加载更多") {
                    page += 1
                    Task { await load(reset: false) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(KTheme.bg)
        .navigationTitle(flyer.store)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "搜商品，如 pasta、caffè")
        .onSubmit(of: .search) {
            page = 1
            Task { await load(reset: true) }
        }
        .task {
            seen.markSeen(flyer)
            await load(reset: true)
        }
        .refreshable {
            page = 1
            await load(reset: true)
        }
    }

    private func load(reset: Bool) async {
        if reset { loading = true }
        errorText = nil
        do {
            let fetched = try await OffersAPI.fetchOffers(
                store: flyer.store, query: query, page: page)
            if reset { offers = fetched } else { offers += fetched }
        } catch {
            errorText = "优惠加载失败，检查网络后下拉重试。卡包功能不受影响。"
        }
        loading = false
    }
}

struct OfferRow: View {
    let offer: Offer
    @EnvironmentObject private var shopping: ShoppingListStore

    var body: some View {
        HStack(spacing: 12) {
            if let image = offer.imageUrl, let url = URL(string: image) {
                AsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: {
                    Color.gray.opacity(0.15)
                }
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(offer.name).font(.subheadline.weight(.medium)).foregroundStyle(KTheme.ink).lineLimit(2)
                HStack(spacing: 6) {
                    if let price = offer.priceEur {
                        Text(String(format: "€%.2f", price))
                            .font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(KTheme.ink)
                    }
                    if let prev = offer.previousPriceEur {
                        Text(String(format: "€%.2f", prev))
                            .font(.caption).strikethrough()
                            .foregroundStyle(.secondary)
                    }
                    if let discount = offer.discountPercent, discount > 0 {
                        Text("-\(Int(discount))%")
                            .font(.caption.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(KTheme.purple.opacity(0.12), in: Capsule())
                            .foregroundStyle(KTheme.purple)
                    }
                }
                if let until = offer.validUntil {
                    Text("至 \(until)" + (offer.conditions.map { " · \($0)" } ?? ""))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                shopping.toggle(offer)
            } label: {
                Image(systemName: shopping.contains(offer) ? "heart.fill" : "heart")
                    .foregroundStyle(shopping.contains(offer) ? KTheme.purple : KTheme.gray.opacity(0.6))
                    .font(.title3)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}

struct ShoppingListView: View {
    @EnvironmentObject private var shopping: ShoppingListStore

    private var grouped: [(String, [ShoppingItem])] {
        Dictionary(grouping: shopping.items, by: { $0.store })
            .sorted { $0.key < $1.key }
            .map { ($0.key, $0.value) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if shopping.items.isEmpty {
                    ContentUnavailableView {
                        Label("待购买清单是空的", systemImage: "cart")
                    } description: {
                        Text("在商店优惠里点爱心，把打折商品加进来。\n优惠过期会自动删除。")
                    }
                } else {
                    List {
                        ForEach(grouped, id: \.0) { store, items in
                            Section(store) {
                                ForEach(items) { item in
                                    HStack(spacing: 12) {
                                        Button {
                                            shopping.toggleDone(item)
                                        } label: {
                                            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(item.done ? KTheme.ink : KTheme.gray.opacity(0.6))
                                                .font(.title3)
                                        }
                                        .buttonStyle(.plain)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name)
                                                .strikethrough(item.done)
                                                .lineLimit(2)
                                            HStack(spacing: 6) {
                                                if let price = item.priceEur {
                                                    Text(String(format: "€%.2f", price))
                                                        .foregroundStyle(KTheme.ink).bold()
                                                }
                                                if let until = item.validUntil {
                                                    Text("至 \(until)")
                                                        .font(.caption).foregroundStyle(.secondary)
                                                }
                                            }
                                        }
                                    }
                                    .swipeActions {
                                        Button(role: .destructive) {
                                            shopping.delete(item)
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .background(KTheme.bg)
            .navigationTitle("待购买")
            .onAppear { shopping.purgeExpired() }
        }
    }
}

/// 附近 50km 商店列表：地址、开门时间、Google 导航
struct NearbyStoresSection: View {
    let flyers: [Flyer]

    private var sorted: [Flyer] {
        flyers.sorted { ($0.distanceKm ?? .infinity) < ($1.distanceKm ?? .infinity) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("附近 50km 商店")
                .font(.title3.bold())
                .padding(.horizontal)
            ForEach(sorted.prefix(20)) { flyer in
                HStack(spacing: 12) {
                    if let logo = flyer.logoUrl, let url = URL(string: logo) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFit()
                        } placeholder: { Color.gray.opacity(0.15) }
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(flyer.nearestStore?.name ?? flyer.store)
                            .font(.subheadline.bold()).lineLimit(1)
                        if let address = flyer.nearestStore?.address {
                            Text(address).font(.caption)
                                .foregroundStyle(.secondary).lineLimit(1)
                        }
                        HStack(spacing: 8) {
                            if let d = flyer.distanceKm {
                                Text(String(format: "%.1f km", d))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            if let hours = flyer.nearestStore?.openingHours {
                                Text(hours).font(.caption)
                                    .foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    Spacer()
                    if let lat = flyer.nearestStore?.latitude,
                       let lng = flyer.nearestStore?.longitude,
                       let url = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lng)") {
                        Link(destination: url) {
                            Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                                .font(.title2)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
            }
        }
    }
}
