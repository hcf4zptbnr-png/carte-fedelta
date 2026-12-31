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
}

struct StorePreset: Identifiable, Hashable {
    var name: String
    var cardName: String
    var colorHex: String
    var id: String { name }
}

enum ItalianStores {
    static let presets: [StorePreset] = [
        .init(name: "Esselunga", cardName: "Fìdaty Card", colorHex: "#E4002B"),
        .init(name: "Coop", cardName: "Carta Socio Coop", colorHex: "#E31837"),
        .init(name: "Conad", cardName: "Carta Insieme", colorHex: "#E2001A"),
        .init(name: "Carrefour", cardName: "Carrefour Club", colorHex: "#004B9B"),
        .init(name: "Lidl", cardName: "Lidl Plus", colorHex: "#0050AA"),
        .init(name: "Eurospin", cardName: "", colorHex: "#FFD200"),
        .init(name: "MD", cardName: "", colorHex: "#F26522"),
        .init(name: "Pam / Panorama", cardName: "Carta Pam", colorHex: "#009444"),
        .init(name: "Iper", cardName: "Carta Vantaggi", colorHex: "#ED1C24"),
        .init(name: "Bennet", cardName: "Bennet Club", colorHex: "#C8102E"),
        .init(name: "Despar / Eurospar / Interspar", cardName: "", colorHex: "#009B3A"),
        .init(name: "Crai", cardName: "Carta Più Crai", colorHex: "#E30613"),
        .init(name: "Sigma", cardName: "", colorHex: "#005CA9"),
        .init(name: "Tigros", cardName: "", colorHex: "#F39200"),
        .init(name: "Basko", cardName: "Carta Basko", colorHex: "#007A3D"),
        .init(name: "Famila / A&O", cardName: "", colorHex: "#E2001A"),
        .init(name: "Unes / U2", cardName: "", colorHex: "#FF6B00"),
        .init(name: "Il Gigante", cardName: "", colorHex: "#D22630"),
        .init(name: "Dok / Famila Market", cardName: "", colorHex: "#0057A8"),
        .init(name: "Eataly", cardName: "", colorHex: "#7A1E2B"),
        .init(name: "NaturaSì", cardName: "", colorHex: "#4C7A34"),
        .init(name: "Decathlon", cardName: "", colorHex: "#0082C3"),
        .init(name: "IKEA", cardName: "IKEA Family", colorHex: "#0058A3"),
        .init(name: "Leroy Merlin", cardName: "", colorHex: "#78BE20"),
        .init(name: "MediaWorld", cardName: "MediaWorld Club", colorHex: "#DF0000"),
        .init(name: "Unieuro", cardName: "", colorHex: "#E30613"),
        .init(name: "Sephora", cardName: "Beauty Insider", colorHex: "#000000"),
        .init(name: "Douglas", cardName: "Douglas Card", colorHex: "#003A3A"),
        .init(name: "Tigotà", cardName: "", colorHex: "#E6007E"),
        .init(name: "Acqua & Sapone", cardName: "", colorHex: "#009FE3"),
        .init(name: "Caddy's", cardName: "", colorHex: "#C8102E"),
        .init(name: "Farmacia", cardName: "", colorHex: "#009B77"),
        .init(name: "PittaRosso", cardName: "", colorHex: "#E4002B"),
        .init(name: "Alcott", cardName: "", colorHex: "#111111"),
        .init(name: "Action", cardName: "", colorHex: "#0057A8"),
        .init(name: "Iperal", cardName: "", colorHex: "#5A4A3A"),
        .init(name: "Aldi", cardName: "", colorHex: "#00005F"),
        .init(name: "Penny", cardName: "", colorHex: "#CD071E"),
        .init(name: "OVS", cardName: "OVS Card", colorHex: "#000000"),
        .init(name: "Carrefour Express", cardName: "", colorHex: "#004B9B"),
        .init(name: "Conad City", cardName: "", colorHex: "#E2001A"),
        .init(name: "Todis", cardName: "", colorHex: "#E30613"),
        .init(name: "In's Mercato", cardName: "", colorHex: "#FFD200"),
        .init(name: "Prix Quality", cardName: "", colorHex: "#009444"),
        .init(name: "Selex / A&O", cardName: "", colorHex: "#005CA9"),
        .init(name: "Viaggiator Goloso (Unes)", cardName: "", colorHex: "#7A1E2B"),
        .init(name: "Bio c' Bon", cardName: "", colorHex: "#4C7A34"),
        .init(name: "dm", cardName: "", colorHex: "#002D5A"),
        .init(name: "Müller", cardName: "", colorHex: "#E30613"),
        .init(name: "Pinalli", cardName: "", colorHex: "#000000"),
        .init(name: "KIKO Milano", cardName: "", colorHex: "#111111"),
        .init(name: "Upim", cardName: "", colorHex: "#E4002B"),
        .init(name: "Terranova", cardName: "", colorHex: "#000000"),
        .init(name: "Bata", cardName: "Bata Club", colorHex: "#E4002B"),
        .init(name: "Deichmann", cardName: "", colorHex: "#009444"),
        .init(name: "Cisalfa Sport", cardName: "", colorHex: "#E30613"),
        .init(name: "Euronics", cardName: "", colorHex: "#0057A8"),
        .init(name: "Trony", cardName: "", colorHex: "#E30613"),
        .init(name: "Expert", cardName: "", colorHex: "#E2001A"),
        .init(name: "Tecnomat (Bricoman)", cardName: "", colorHex: "#F39200"),
        .init(name: "OBI", cardName: "", colorHex: "#F26522"),
        .init(name: "Maisons du Monde", cardName: "", colorHex: "#5A4A3A"),
        .init(name: "Primark", cardName: "", colorHex: "#00A9CE"),
        .init(name: "Uniqlo", cardName: "", colorHex: "#E60012"),
        .init(name: "Calzedonia", cardName: "", colorHex: "#000000"),
        .init(name: "Intimissimi", cardName: "", colorHex: "#000000"),
        .init(name: "Tezenis", cardName: "", colorHex: "#E6007E"),
        .init(name: "Yamamay", cardName: "", colorHex: "#E4002B"),
        .init(name: "Mango", cardName: "", colorHex: "#111111"),
        .init(name: "Altro / 其他", cardName: "", colorHex: "#1F6FEB")
    ]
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
