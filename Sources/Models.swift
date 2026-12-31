import SwiftUI

enum BarcodeKind: String, Codable, CaseIterable, Identifiable {
    case ean13 = "EAN-13"
    case ean8 = "EAN-8"
    case code128 = "Code 128"
    case code39 = "Code 39"
    case qr = "QR 二维码"
    case pdf417 = "PDF417"
    case aztec = "Aztec"
    case dataMatrix = "Data Matrix"
    case itf14 = "ITF-14"
    case upce = "UPC-E"

    var id: String { rawValue }
}

struct LoyaltyCard: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var storeName: String
    var cardName: String = ""
    var number: String
    var kind: BarcodeKind = .ean13
    var colorHex: String = "#1F6FEB"
    var note: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    /// 官网域名，仅用于下载公司 logo；旧数据没有此字段时按店名自动匹配。
    var domain: String = ""

    /// 实际用于下载 logo 的域名：优先卡上存的，其次按店名查名单。
    var resolvedDomain: String {
        let own = LogoStore.sanitizeDomain(domain)
        if !own.isEmpty { return own }
        return ItalianStores.domain(forStoreName: storeName)
    }

    enum CodingKeys: String, CodingKey {
        case id, storeName, cardName, number, kind, colorHex, note, isFavorite, createdAt, domain
    }

    init(storeName: String, number: String) {
        self.storeName = storeName
        self.number = number
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        storeName = try c.decode(String.self, forKey: .storeName)
        cardName = try c.decodeIfPresent(String.self, forKey: .cardName) ?? ""
        number = try c.decode(String.self, forKey: .number)
        kind = try c.decodeIfPresent(BarcodeKind.self, forKey: .kind) ?? .ean13
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#1F6FEB"
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        domain = try c.decodeIfPresent(String.self, forKey: .domain) ?? ""
    }
}

struct StorePreset: Identifiable, Hashable {
    var name: String
    var cardName: String
    var colorHex: String
    var domain: String
    var id: String { name }
}

enum ItalianStores {
    static let customName = "Altro / 其他"

    /// 旧版本合并名称 -> 新名单单独公司名，保证已有卡自动补 logo。
    static let aliases: [String: String] = [
        "Famila / A&O": "Famila",
        "Selex / A&O": "Selex",
        "Pam / Panorama": "Pam",
        "Despar / Eurospar / Interspar": "Despar",
        "Unes / U2": "Unes",
        "Dok / Famila Market": "Dok",
        "Viaggiator Goloso (Unes)": "Viaggiator Goloso",
        "Tecnomat (Bricoman)": "Tecnomat",
        "Cisalfa": "Cisalfa Sport",
        "KIKO": "KIKO Milano",
        "In's": "In's Mercato",
        "Prix": "Prix Quality",
        "Gigante": "Il Gigante"
    ]

    static func preset(forStoreName name: String) -> StorePreset? {
        let target = aliases[name] ?? name
        if let exact = presets.first(where: { $0.name == target }) { return exact }
        return presets.first {
            $0.name.localizedCaseInsensitiveCompare(target) == .orderedSame
        }
    }

    static func domain(forStoreName name: String) -> String {
        preset(forStoreName: name)?.domain ?? ""
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
