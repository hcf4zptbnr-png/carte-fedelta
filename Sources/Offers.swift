import Foundation
import CoreLocation
import MapKit

// MARK: - Prezzi in Vista 公开 API（只下载优惠，绝不上传卡号）
// 文档: https://www.prezzinvista.it/developers/  数据需注明来源。

struct Flyer: Decodable, Identifiable {
    var store: String
    var validFrom: String?
    var validUntil: String?
    var offers: Int?
    var distanceKm: Double?
    var nearestStore: NearestStore?
    var url: String?
    var logoUrl: String?

    var id: String { store + "|" + (validUntil ?? "") }

    enum CodingKeys: String, CodingKey {
        case store, offers, url
        case validFrom = "valid_from"
        case validUntil = "valid_until"
        case distanceKm = "distance_km"
        case nearestStore = "nearest_store"
        case logoUrl = "logo_url"
    }
}

struct NearestStore: Decodable {
    var store: String?
    var name: String?
    var address: String?
    var distanceKm: Double?
    var latitude: Double?
    var longitude: Double?
    var openingHours: String?

    enum CodingKeys: String, CodingKey {
        case store, name, address, latitude, longitude
        case distanceKm = "distance_km"
        case openingHours = "opening_hours"
    }
}

struct FlyersResponse: Decodable {
    var flyers: [Flyer]
}

struct Offer: Decodable, Identifiable, Hashable {
    var name: String
    var brand: String?
    var priceEur: Double?
    var previousPriceEur: Double?
    var discountPercent: Double?
    var size: String?
    var conditions: String?
    var store: String
    var validFrom: String?
    var validUntil: String?
    var url: String?
    var imageUrl: String?

    var id: String { store + "|" + name + "|" + (validUntil ?? "") }

    enum CodingKeys: String, CodingKey {
        case name, brand, size, conditions, store, url
        case priceEur = "price_eur"
        case previousPriceEur = "previous_price_eur"
        case discountPercent = "discount_percent"
        case validFrom = "valid_from"
        case validUntil = "valid_until"
        case imageUrl = "image_url"
    }
}

struct OffersResponse: Decodable {
    var offers: [Offer]
    var total: Int?
}

enum OffersAPI {
    static let base = "https://www.prezzinvista.it/api/v1"

    /// 当前位置 50km 内的 volantini。只发送坐标查附近商店，不带任何卡号；
    /// 接口说明位置只用于本次回答、不保存。无定位时默认米兰。
    static func fetchFlyers(latitude: Double? = nil, longitude: Double? = nil) async throws -> [Flyer] {
        var comps = URLComponents(string: base + "/flyers")!
        var items = [
            URLQueryItem(name: "radius_km", value: "50"),
            URLQueryItem(name: "limit", value: "100")
        ]
        if let latitude, let longitude {
            items.append(URLQueryItem(name: "latitude", value: String(latitude)))
            items.append(URLQueryItem(name: "longitude", value: String(longitude)))
        } else {
            items.append(URLQueryItem(name: "city", value: "Milano"))
        }
        comps.queryItems = items
        let (data, _) = try await URLSession.shared.data(from: comps.url!)
        return try JSONDecoder().decode(FlyersResponse.self, from: data).flyers
    }

    static func fetchOffers(store: String, query: String = "", page: Int = 1,
                            latitude: Double? = nil, longitude: Double? = nil) async throws -> [Offer] {
        var comps = URLComponents(string: base + "/offers")!
        var items = [
            URLQueryItem(name: "radius_km", value: "50"),
            URLQueryItem(name: "stores", value: store),
            URLQueryItem(name: "sort", value: "discount"),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "page", value: String(page))
        ]
        if let latitude, let longitude {
            items.append(URLQueryItem(name: "latitude", value: String(latitude)))
            items.append(URLQueryItem(name: "longitude", value: String(longitude)))
        } else {
            items.append(URLQueryItem(name: "city", value: "Milano"))
        }
        if !query.isEmpty {
            items.append(URLQueryItem(name: "query", value: query))
        }
        comps.queryItems = items
        let (data, _) = try await URLSession.shared.data(from: comps.url!)
        return try JSONDecoder().decode(OffersResponse.self, from: data).offers
    }
}

/// 把卡包里的商店名映射到 API 的连锁名
enum StoreNameMap {
    static func apiName(for storeName: String) -> String {
        let lower = storeName.lowercased()
        let rules: [(String, String)] = [
            ("esselunga", "Esselunga"), ("coop", "Coop"), ("conad", "Conad"),
            ("carrefour", "Carrefour"), ("lidl", "Lidl"), ("eurospin", "Eurospin"),
            ("pam", "Pam"), ("panorama", "Pam"), ("iperal", "Iperal"),
            ("iper", "Iper"), ("bennet", "Bennet"), ("despar", "Despar"),
            ("eurospar", "Despar"), ("interspar", "Despar"), ("crai", "Crai"),
            ("sigma", "Sigma"), ("tigros", "Tigros"), ("basko", "Basko"),
            ("famila", "Famila"), ("unes", "Unes"), ("gigante", "Il Gigante"),
            ("dok", "Dok"), ("eataly", "Eataly"), ("naturas", "NaturaSì"),
            ("decathlon", "Decathlon"), ("ikea", "IKEA"),
            ("leroy", "Leroy Merlin"), ("mediaworld", "MediaWorld"),
            ("unieuro", "Unieuro"), ("sephora", "Sephora"),
            ("douglas", "Douglas"), ("tigot", "Tigotà"),
            ("acqua", "Acqua & Sapone"), ("caddy", "Caddy's"),
            ("pittarosso", "PittaRosso"), ("alcott", "Alcott"),
            ("action", "Action"), ("aldi", "Aldi"), ("penny", "Penny"),
            ("md", "MD"), ("ovs", "OVS"), ("h&m", "H&M"), ("zara", "Zara")
        ]
        for (key, value) in rules where lower.contains(key) {
            return value
        }
        return storeName
    }
}

// MARK: - 待购买清单（本地，过期自动删）

struct ShoppingItem: Identifiable, Codable, Equatable {
    var id: String
    var store: String
    var name: String
    var priceEur: Double?
    var previousPriceEur: Double?
    var discountPercent: Double?
    var validUntil: String?
    var imageUrl: String?
    var url: String?
    var addedAt: Date = Date()
    var done: Bool = false
}

@MainActor
final class ShoppingListStore: ObservableObject {
    @Published private(set) var items: [ShoppingItem] = []

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("shopping-list.json")
    }

    init() {
        load()
        purgeExpired()
    }

    func contains(_ offer: Offer) -> Bool {
        items.contains { $0.id == offer.id }
    }

    func toggle(_ offer: Offer) {
        if contains(offer) {
            items.removeAll { $0.id == offer.id }
        } else {
            items.insert(ShoppingItem(
                id: offer.id, store: offer.store, name: offer.name,
                priceEur: offer.priceEur, previousPriceEur: offer.previousPriceEur,
                discountPercent: offer.discountPercent, validUntil: offer.validUntil,
                imageUrl: offer.imageUrl, url: offer.url
            ), at: 0)
        }
        save()
    }

    func toggleDone(_ item: ShoppingItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].done.toggle()
        save()
    }

    func delete(_ item: ShoppingItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    /// 优惠过期自动删除
    func purgeExpired() {
        let today = Self.dateString(Date())
        let before = items.count
        items.removeAll { item in
            if let until = item.validUntil, until < today { return true }
            return false
        }
        if items.count != before { save() }
    }

    static func dateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Europe/Rome")
        return f.string(from: date)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([ShoppingItem].self, from: data) {
            items = decoded
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(items) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

// MARK: - 已看优惠（圆圈变色，本地记录）

@MainActor
final class SeenFlyersStore: ObservableObject {
    @Published private(set) var seenIDs: Set<String> = []

    private let key = "seenFlyerIDs"

    init() {
        seenIDs = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    func isSeen(_ flyer: Flyer) -> Bool { seenIDs.contains(flyer.id) }

    func markSeen(_ flyer: Flyer) {
        seenIDs.insert(flyer.id)
        UserDefaults.standard.set(Array(seenIDs), forKey: key)
    }
}

// MARK: - 定位：只在本地算离哪家店近，不上传

struct NearbyStoreDetail {
    var name: String
    var address: String?
    var distance: Double
    var latitude: Double
    var longitude: Double
}

@MainActor
final class NearbyStoreFinder: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var nearestByStore: [String: (name: String, distance: Double)] = [:]
    @Published var detailByStore: [String: NearbyStoreDetail] = [:]
    @Published var authorizationDenied = false
    @Published var currentLocation: CLLocation?

    private let manager = CLLocationManager()
    private var pendingStoreNames: [String] = []

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func refresh(storeNames: [String]) {
        pendingStoreNames = Array(Set(storeNames)).prefix(20).map { $0 }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            authorizationDenied = true
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse ||
           manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        } else if manager.authorizationStatus == .denied ||
                  manager.authorizationStatus == .restricted {
            authorizationDenied = true
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location
        let names = pendingStoreNames
        Task {
            var result: [String: (String, Double)] = [:]
            var details: [String: NearbyStoreDetail] = [:]
            for name in names {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = name
                request.region = MKCoordinateRegion(
                    center: location.coordinate,
                    latitudinalMeters: 100_000, longitudinalMeters: 100_000)
                request.resultTypes = .pointOfInterest
                if let response = try? await MKLocalSearch(request: request).start(),
                   let item = response.mapItems.min(by: {
                       $0.placemark.location?.distance(from: location) ?? .infinity <
                       $1.placemark.location?.distance(from: location) ?? .infinity
                   }),
                   let itemLocation = item.placemark.location {
                    let distance = itemLocation.distance(from: location)
                    if distance <= 50_000 {
                        result[name] = (item.name ?? name, distance)
                        let pm = item.placemark
                        let street = [pm.thoroughfare, pm.subThoroughfare]
                            .compactMap { $0 }.joined(separator: " ")
                        let address = [street.isEmpty ? nil : street,
                                       pm.postalCode, pm.locality]
                            .compactMap { $0 }.joined(separator: ", ")
                        details[name] = NearbyStoreDetail(
                            name: item.name ?? name,
                            address: address.isEmpty ? nil : address,
                            distance: distance,
                            latitude: itemLocation.coordinate.latitude,
                            longitude: itemLocation.coordinate.longitude)
                    }
                }
            }
            nearestByStore = result
            detailByStore = details
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
