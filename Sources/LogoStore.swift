import SwiftUI
import UIKit

/// 公司 logo 下载与本地缓存。
/// 联网仅下载 logo 图片（高清 logo 源，失败回退 Google favicon），
/// 缓存到 Documents/logos/，离线显示；超过 7 天后台重新下载比对更新，
/// 失败保留旧缓存。会员卡数据不参与任何联网。
@MainActor
final class LogoStore: ObservableObject {
    static let shared = LogoStore()

    /// logo 更新后递增，驱动界面刷新。
    @Published private(set) var version = 0

    private var memoryCache: [String: UIImage] = [:]
    private var inFlight: Set<String> = []
    private let staleInterval: TimeInterval = 7 * 24 * 3600

    private var logosDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("logos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 把用户输入的网址/域名整理成纯域名，如 https://www.esselunga.it/x -> esselunga.it
    nonisolated static func sanitizeDomain(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if s.isEmpty { return "" }
        for prefix in ["https://", "http://"] where s.hasPrefix(prefix) {
            s = String(s.dropFirst(prefix.count))
        }
        if let slash = s.firstIndex(of: "/") { s = String(s[..<slash]) }
        if s.hasPrefix("www.") { s = String(s.dropFirst(4)) }
        if let colon = s.firstIndex(of: ":") { s = String(s[..<colon]) }
        return s.contains(".") ? s : ""
    }

    private func fileURL(for domain: String) -> URL {
        let safe = domain.replacingOccurrences(of: "/", with: "_")
        return logosDir.appendingPathComponent("\(safe).png")
    }

    /// 同步读缓存（内存 -> 本地文件），没有返回 nil。
    func cachedImage(for domain: String) -> UIImage? {
        let d = Self.sanitizeDomain(domain)
        guard !d.isEmpty else { return nil }
        if let img = memoryCache[d] { return img }
        if let data = try? Data(contentsOf: fileURL(for: d)),
           let img = UIImage(data: data) {
            memoryCache[d] = img
            return img
        }
        return nil
    }

    /// 确保 logo 已下载：无缓存立即下载；缓存超过 7 天后台重新下载比对。
    func ensureLogo(domain: String) {
        let d = Self.sanitizeDomain(domain)
        guard !d.isEmpty, !inFlight.contains(d) else { return }
        let url = fileURL(for: d)
        if FileManager.default.fileExists(atPath: url.path) {
            let mtime = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
            if let mtime, Date().timeIntervalSince(mtime) < staleInterval { return }
        }
        inFlight.insert(d)
        Task { await download(domain: d) }
    }

    /// App 打开时调用：为所有已添加卡检查 logo（新卡下载、旧缓存超 7 天更新）。
    func refreshLogos(for cards: [LoyaltyCard]) {
        for domain in Set(cards.map { $0.resolvedDomain }) where !domain.isEmpty {
            ensureLogo(domain: domain)
        }
    }

    private func download(domain: String) async {
        defer { inFlight.remove(domain) }
        // Clearbit Logo API 已于 2025-12 停服。改从多个免 key 源下载，
        // 挑像素尺寸最大的一张（拒绝 SVG，UIImage 无法解码），保证高清。
        let candidates = [
            "https://logos.hunter.io/\(domain)",
            "https://icons.duckduckgo.com/ip3/\(domain).ico",
            "https://www.google.com/s2/favicons?domain=\(domain)&sz=256",
            "https://www.google.com/s2/favicons?domain=\(domain)&sz=128"
        ]
        var best: (data: Data, image: UIImage, pixels: CGFloat)?
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  data.count > 200, let image = UIImage(data: data) else { continue }
            let pixels = image.size.width * image.scale * image.size.height * image.scale
            if best == nil || pixels > best!.pixels {
                best = (data, image, pixels)
            }
            // 已拿到足够高清的就不用再试后面的源
            if image.size.width * image.scale >= 256 { break }
        }
        if let best {
            let file = fileURL(for: domain)
            let old = try? Data(contentsOf: file)
            if old != best.data {
                try? best.data.write(to: file, options: .atomic)
                memoryCache[domain] = best.image
                version += 1
            } else {
                try? FileManager.default.setAttributes(
                    [.modificationDate: Date()], ofItemAtPath: file.path)
                if memoryCache[domain] == nil { memoryCache[domain] = best.image }
            }
            return
        }
        // 全部失败：保留旧缓存，不做任何事
    }
}

/// 白色圆角块内显示公司真 logo（contain），没有时显示首字母。
struct StoreLogoView: View {
    let storeName: String
    let domain: String
    let colorHex: String
    var width: CGFloat = 64
    var height: CGFloat = 48
    var cornerRadius: CGFloat = 12

    @ObservedObject private var logos = LogoStore.shared

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color.white)
                .frame(width: width, height: height)
            if let image = logos.cachedImage(for: domain) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(6)
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            } else {
                Text(String(storeName.prefix(1)).uppercased())
                    .font(.headline.bold())
                    .foregroundStyle(Color(hex: colorHex))
            }
        }
        .frame(width: width, height: height)
        .task { logos.ensureLogo(domain: domain) }
    }
}
