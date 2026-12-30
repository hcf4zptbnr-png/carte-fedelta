import Foundation

@MainActor
final class CardStore: ObservableObject {
    @Published private(set) var cards: [LoyaltyCard] = []

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("loyalty-cards.json")
    }

    init() {
        load()
    }

    func add(_ card: LoyaltyCard) {
        cards.insert(card, at: 0)
        save()
    }

    func update(_ card: LoyaltyCard) {
        guard let idx = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[idx] = card
        save()
    }

    func delete(_ card: LoyaltyCard) {
        cards.removeAll { $0.id == card.id }
        save()
    }

    func toggleFavorite(_ card: LoyaltyCard) {
        var copy = card
        copy.isFavorite.toggle()
        update(copy)
    }

    /// 导出备份文件（JSON），由用户自己保存/分享，App 不联网。
    func exportFileURL() -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(cards) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("carte-fedelta-backup.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// 从备份导入：按卡号+商店去重合并，不覆盖已有卡。
    func importBackup(from url: URL) -> Int {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return 0 }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let imported = try? decoder.decode([LoyaltyCard].self, from: data) else { return 0 }
        var added = 0
        for card in imported {
            let exists = cards.contains {
                $0.number == card.number && $0.storeName == card.storeName
            }
            if !exists {
                cards.append(card)
                added += 1
            }
        }
        if added > 0 { save() }
        return added
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([LoyaltyCard].self, from: data) {
            cards = decoded
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(cards) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
