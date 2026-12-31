import SwiftUI
import UIKit

/// 公司 logo 下载与本地缓存。
/// 优先从公司官网抓高清图标（apple-touch-icon / 首页 link icon / manifest icons，
/// 常有 180-512px），再回退 Hunter / DuckDuckGo / Google favicon，多源择最大最清晰。
/// 缓存到 Documents/logos/，离线显示；超过 7 天后台重新下载比对更新，失败保留旧缓存。
/// 联网仅下载 logo 图片，会员卡数据不参与任何联网。
@MainActor
final class LogoStore: ObservableObject {
    static let shared = LogoStore()

    /// logo 更新后递增，驱动界面刷新。
    @Published private(set) var version = 0

    /// 缓存版本：旧版可能抓到 og:image 宣传照片（如 Esselunga 被子图），
    /// 版本升级时清空旧缓存重新抓取，避免错误图片残留。
    private static let cacheVersion = 2

    private var memoryCache: [String: UIImage] = [:]
    private var styleCache: [String: LogoStyle] = [:]
    private var inFlight: Set<String> = []
    private let staleInterval: TimeInterval = 7 * 24 * 3600

    private init() {
        let key = "logoCacheVersion"
        if UserDefaults.standard.integer(forKey: key) < Self.cacheVersion {
            let docs = FileManager.default.urls(for: .documentDirectory,
                                                in: .userDomainMask)[0]
            let dir = docs.appendingPathComponent("logos", isDirectory: true)
            try? FileManager.default.removeItem(at: dir)
            UserDefaults.standard.set(Self.cacheVersion, forKey: key)
        }
    }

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

    /// logo 的底色/明暗分析（决定卡面颜色和备注文字颜色），带缓存。
    func style(for domain: String, brandColorHex: String) -> LogoStyle {
        let d = Self.sanitizeDomain(domain)
        if let cached = styleCache[d] { return cached }
        let style = LogoStyle.analyze(image: cachedImage(for: d),
                                      brandColor: Color(hex: brandColorHex))
        if !d.isEmpty { styleCache[d] = style }
        return style
    }

    /// 确保 logo 已下载：无缓存立即下载；缓存超过 7 天后台重新下载比对。
    /// 旧版本下载的低清 logo（<128px）也立即重抓高清版，不等 7 天。
    func ensureLogo(domain: String) {
        let d = Self.sanitizeDomain(domain)
        guard !d.isEmpty, !inFlight.contains(d) else { return }
        let url = fileURL(for: d)
        if FileManager.default.fileExists(atPath: url.path) {
            let mtime = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
            let fresh = mtime.map { Date().timeIntervalSince($0) < staleInterval } ?? false
            let bigEnough = (cachedImage(for: d)?.pixelWidth ?? 0) >= 128
            if fresh && bigEnough { return }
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
        guard let best = await LogoFetcher.fetchBestLogo(domain: domain),
              let image = UIImage(data: best) else { return }
        let file = fileURL(for: domain)
        let old = try? Data(contentsOf: file)
        // 新图不比旧图清晰就不替换（避免官网临时故障时把高清换成低清）
        if let old, let oldImage = UIImage(data: old),
           LogoFetcher.score(of: oldImage) > LogoFetcher.score(of: image) {
            try? FileManager.default.setAttributes(
                [.modificationDate: Date()], ofItemAtPath: file.path)
            return
        }
        if old != best {
            try? best.write(to: file, options: .atomic)
            memoryCache[domain] = image
            styleCache[domain] = nil
            version += 1
        } else {
            try? FileManager.default.setAttributes(
                [.modificationDate: Date()], ofItemAtPath: file.path)
            if memoryCache[domain] == nil { memoryCache[domain] = image }
        }
    }
}

extension UIImage {
    var pixelWidth: Int { cgImage?.width ?? Int(size.width * scale) }
    var pixelHeight: Int { cgImage?.height ?? Int(size.height * scale) }
}

/// logo 底色分析结果：卡面用什么颜色、文字用黑还是白。
struct LogoStyle {
    var background: Color
    var isDarkBackground: Bool
    var hasTransparency: Bool

    static func analyze(image: UIImage?, brandColor: Color) -> LogoStyle {
        guard let image, let cg = image.cgImage else {
            return LogoStyle(background: brandColor,
                             isDarkBackground: brandColor.luminance < 0.6,
                             hasTransparency: false)
        }
        // 缩到 24x24 采样：透明占比、四角颜色、不透明像素平均亮度
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &pixels, width: side, height: side,
                                  bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            return LogoStyle(background: brandColor,
                             isDarkBackground: brandColor.luminance < 0.6,
                             hasTransparency: false)
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        var transparent = 0
        var lumSum = 0.0, opaque = 0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let a = Double(pixels[i + 3]) / 255
            if a < 0.15 { transparent += 1; continue }
            // premultiplied 还原
            let r = min(1, Double(pixels[i]) / 255 / max(a, 0.01))
            let g = min(1, Double(pixels[i + 1]) / 255 / max(a, 0.01))
            let b = min(1, Double(pixels[i + 2]) / 255 / max(a, 0.01))
            lumSum += 0.2126 * r + 0.7152 * g + 0.0722 * b
            opaque += 1
        }
        let transparentRatio = Double(transparent) / Double(side * side)
        let avgLum = opaque > 0 ? lumSum / Double(opaque) : 0
        // 不透明像素平均色（判断 logo 本身颜色与品牌色是否撞色）
        var avgR = 0.0, avgG = 0.0, avgB = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let a = Double(pixels[i + 3]) / 255
            guard a >= 0.15 else { continue }
            avgR += min(1, Double(pixels[i]) / 255 / max(a, 0.01))
            avgG += min(1, Double(pixels[i + 1]) / 255 / max(a, 0.01))
            avgB += min(1, Double(pixels[i + 2]) / 255 / max(a, 0.01))
        }
        if opaque > 0 {
            avgR /= Double(opaque); avgG /= Double(opaque); avgB /= Double(opaque)
        }
        if transparentRatio > 0.15 {
            // 透明底 logo：整卡同色铺满。logo 偏白或与品牌色不撞色 -> 品牌色卡面；
            // logo 本身就是品牌色（如红 logo 配红卡面会看不见）-> 整卡白色，仍是一色融合。
            var br: CGFloat = 0, bg2: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
            UIColor(brandColor).getRed(&br, green: &bg2, blue: &bb, alpha: &ba)
            let dist = abs(avgR - Double(br)) + abs(avgG - Double(bg2))
                + abs(avgB - Double(bb))
            let lumClash = abs(avgLum - brandColor.luminance) < 0.18
            if avgLum > 0.82 || (dist > 0.55 && !lumClash) {
                return LogoStyle(background: brandColor,
                                 isDarkBackground: brandColor.luminance < 0.6,
                                 hasTransparency: true)
            }
            return LogoStyle(background: .white, isDarkBackground: false,
                             hasTransparency: true)
        }
        // 不透明：取四边像素的众数色（量化后最常见）做卡面，
        // 整卡同色延展铺满，和 logo 背景无缝一体，不出现两色边框。
        var counts: [Int: (n: Int, r: Double, g: Double, b: Double)] = [:]
        func sampleEdge(_ idx: Int) {
            let r = Double(pixels[idx * 4]) / 255
            let g = Double(pixels[idx * 4 + 1]) / 255
            let b = Double(pixels[idx * 4 + 2]) / 255
            let key = (Int(r * 15) << 8) | (Int(g * 15) << 4) | Int(b * 15)
            var e = counts[key] ?? (0, 0, 0, 0)
            e.n += 1; e.r += r; e.g += g; e.b += b
            counts[key] = e
        }
        for x in 0..<side {
            sampleEdge(x)                          // 上边
            sampleEdge((side - 1) * side + x)      // 下边
            sampleEdge(x * side)                   // 左边
            sampleEdge(x * side + side - 1)        // 右边
        }
        if let top = counts.values.max(by: { $0.n < $1.n }), top.n > 0 {
            let bg = Color(red: top.r / Double(top.n),
                           green: top.g / Double(top.n),
                           blue: top.b / Double(top.n))
            return LogoStyle(background: bg, isDarkBackground: bg.luminance < 0.6,
                             hasTransparency: false)
        }
        return LogoStyle(background: brandColor,
                         isDarkBackground: brandColor.luminance < 0.6,
                         hasTransparency: false)
    }
}

extension Color {
    var luminance: Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return Double(0.2126 * r + 0.7152 * g + 0.0722 * b)
    }
}

/// 从官网 + 第三方源并发抓 logo，挑最清晰的一张。全部 nonisolated，避免 MainActor 问题。
enum LogoFetcher {
    private static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    /// 清晰度评分：卡片上 logo 显示区约 140x64pt，Retina 需要约 420x192px。
    nonisolated static func score(of image: UIImage) -> Double {
        let w = Double(image.pixelWidth), h = Double(image.pixelHeight)
        guard w >= 16, h >= 16 else { return 0 }
        // icon 类图片不会超过 1024px；更大基本是宣传照片/横幅，直接拒绝
        guard w <= 1024, h <= 1024 else { return 0 }
        let aspect = w / h
        // 过宽/过高是横幅或照片特征，拒绝（真 logo/icon 宽高比在 0.4-3.5 内）
        guard aspect <= 3.5, aspect >= 0.4 else { return 0 }
        // 照片特征：颜色极杂。缩到 32x32 量化计数，icon 通常几十色，照片几百色。
        if isPhotoLike(image) { return 0 }
        var s = min(w / 420, h / 192)
        s = min(s, 2)
        return s + min(w * h, 512 * 512) / (512 * 512) * 0.05
    }

    /// 照片检测：32x32 采样、每通道 4bit 量化后数 distinct 颜色。
    /// logo/icon 是扁平色块（通常 <120 色），照片（被子/商品图）颜色几百种。
    nonisolated static func isPhotoLike(_ image: UIImage) -> Bool {
        guard let cg = image.cgImage else { return false }
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &pixels, width: side, height: side,
                                  bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        var colors = Set<Int>()
        var opaque = 0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            guard pixels[i + 3] > 40 else { continue }
            opaque += 1
            let key = (Int(pixels[i]) >> 4) << 8
                | (Int(pixels[i + 1]) >> 4) << 4
                | (Int(pixels[i + 2]) >> 4)
            colors.insert(key)
        }
        return opaque > side * side / 2 && colors.count > 220
    }

    nonisolated static func fetchBestLogo(domain: String) async -> Data? {
        var candidates: [URL] = []
        // 1) 官网标准图标路径（通常 180px）
        for host in ["www.\(domain)", domain] {
            for path in ["/apple-touch-icon.png", "/apple-touch-icon-precomposed.png"] {
                if let u = URL(string: "https://\(host)\(path)") { candidates.append(u) }
            }
        }
        // 2) 官网首页 HTML：只取 link icon / apple-touch-icon / manifest icons
        //    （绝不取 og:image 和头部 img，那是宣传照片/横幅，不是 logo）
        candidates += await homepageCandidates(domain: domain)
        // 3) 第三方回退源
        for s in ["https://logos.hunter.io/\(domain)",
                  "https://icons.duckduckgo.com/ip3/\(domain).ico",
                  "https://www.google.com/s2/favicons?domain=\(domain)&sz=256",
                  "https://www.google.com/s2/favicons?domain=\(domain)&sz=128"] {
            if let u = URL(string: s) { candidates.append(u) }
        }
        // 去重、限量、并发下载
        var seen = Set<String>()
        let urls = candidates.filter { seen.insert($0.absoluteString).inserted }
            .prefix(24)
        let results: [(Data, Double)] = await withTaskGroup(
            of: (Data, Double)?.self
        ) { group in
            for url in urls {
                group.addTask {
                    guard let data = await fetch(url, accept: "image/*"),
                          data.count > 200,
                          let image = UIImage(data: data) else { return nil }
                    let s = score(of: image)
                    return s > 0 ? (data, s) : nil
                }
            }
            var out: [(Data, Double)] = []
            for await r in group { if let r { out.append(r) } }
            return out
        }
        return results.max { $0.1 < $1.1 }?.0
    }

    nonisolated private static func fetch(_ url: URL, accept: String) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(accept, forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200
        else { return nil }
        return data
    }

    /// 抓首页 HTML 解析图标候选；manifest 再单独抓一次解析 icons。
    nonisolated private static func homepageCandidates(domain: String) async -> [URL] {
        for host in ["www.\(domain)", domain] {
            guard let home = URL(string: "https://\(host)/"),
                  let data = await fetch(home, accept: "text/html"),
                  let html = String(data: data, encoding: .utf8)
                      ?? String(data: data, encoding: .isoLatin1)
            else { continue }
            var urls: [URL] = []
            var manifestURL: URL?
            for tag in tags(in: html, name: "link") {
                let rel = attr(tag, "rel")?.lowercased() ?? ""
                guard let href = attr(tag, "href"),
                      let url = URL(string: href, relativeTo: home)?.absoluteURL
                else { continue }
                if rel.contains("manifest") {
                    manifestURL = url
                } else if rel.contains("icon"), !href.lowercased().hasSuffix(".svg") {
                    urls.append(url)
                }
            }
            if let manifestURL,
               let mdata = await fetch(manifestURL, accept: "application/json"),
               let obj = try? JSONSerialization.jsonObject(with: mdata) as? [String: Any],
               let icons = obj["icons"] as? [[String: Any]] {
                for icon in icons {
                    if let src = icon["src"] as? String,
                       !src.lowercased().hasSuffix(".svg"),
                       let url = URL(string: src, relativeTo: manifestURL)?.absoluteURL {
                        urls.append(url)
                    }
                }
            }
            if !urls.isEmpty { return urls }
        }
        return []
    }

    nonisolated private static func tags(in html: String, name: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: "<\(name)\\b[^>]*>", options: [.caseInsensitive]) else { return [] }
        let range = NSRange(html.startIndex..., in: html)
        return regex.matches(in: html, range: range).compactMap {
            Range($0.range, in: html).map { String(html[$0]) }
        }
    }

    nonisolated private static func attr(_ tag: String, _ name: String) -> String? {
        let pattern = "\\b\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')"
        guard let regex = try? NSRegularExpression(
            pattern: pattern, options: [.caseInsensitive]),
              let m = regex.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag))
        else { return nil }
        for i in 1...2 {
            if let r = Range(m.range(at: i), in: tag) { return String(tag[r]) }
        }
        return nil
    }
}

/// Klarna 式品牌卡面：品牌色/ logo 底色满幅圆角矩形（真卡比例 1.55:1），
/// logo 居中大显示，左下角备注小字（有才显示），右上角收藏星。
struct BrandCardView: View {
    let storeName: String
    let domain: String
    let colorHex: String
    var note: String = ""
    var isFavorite: Bool = false

    @ObservedObject private var logos = LogoStore.shared

    var body: some View {
        let image = logos.cachedImage(for: domain)
        // 抓不到 logo 或低于 128px：不用糊图、不用字母块，
        // 照 Klarna 用纯品牌色满幅卡面 + 公司字体样式的 logo 文字。
        let useWordmark = image == nil || (image?.pixelWidth ?? 0) < 128
        let preset = ItalianStores.preset(forStoreName: storeName)
        let brandColor = Color(hex: preset?.colorHex ?? colorHex)
        let style = logos.style(for: domain, brandColorHex: colorHex)
        let faceColor = useWordmark ? brandColor : style.background
        let isDarkFace = useWordmark ? brandColor.luminance < 0.6
                                     : style.isDarkBackground
        let fg: Color = isDarkFace ? .white : KTheme.ink
        ZStack {
            faceColor
            if let image, !useWordmark {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    // 不透明 logo 不留边距，卡面已是其边缘同色，整卡融合一体；
                    // 透明底 logo 在同色卡面上居中留白。
                    .padding(.horizontal, style.hasTransparency ? 34 : 0)
                    .padding(.vertical, style.hasTransparency ? 22 : 0)
            } else {
                BrandWordmarkView(
                    text: preset?.displayWordmark ?? storeName,
                    fontStyle: preset?.fontStyle ?? .rounded,
                    color: (preset?.textColorHex.isEmpty == false)
                        ? Color(hex: preset!.textColorHex) : fg)
            }
            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(fg)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(
                        (isDarkFace ? Color.white : Color.black)
                            .opacity(0.22),
                        in: Capsule())
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .bottomLeading)
                    .padding(10)
            }
            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(fg.opacity(0.9))
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .topTrailing)
                    .padding(10)
            }
        }
        .aspectRatio(1.55, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.black.opacity(0.05), lineWidth: 1))
        .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
        .task { logos.ensureLogo(domain: domain) }
    }
}

/// 品牌文字卡面：公司名按其 logo 字体风格居中显示，字号随卡面宽度自适应。
struct BrandWordmarkView: View {
    let text: String
    let fontStyle: BrandFontStyle
    let color: Color

    var body: some View {
        GeometryReader { geo in
            // 按文字长度估算字号，长名字自动缩小，始终一行居中
            let size = min(geo.size.height * 0.34,
                           geo.size.width * 1.55 / CGFloat(max(text.count, 4)))
            Text(text)
                .font(fontStyle.font(size: size))
                .tracking(fontStyle.tracking(forSize: size))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .padding(.horizontal, 14)
    }
}

extension BrandFontStyle {
    func font(size: CGFloat) -> Font {
        switch self {
        case .rounded:
            return .system(size: size, weight: .bold, design: .rounded)
        case .boldItalic:
            return .system(size: size, weight: .heavy, design: .rounded).italic()
        case .serif:
            return .system(size: size, weight: .bold, design: .serif)
        case .serifItalic:
            return .system(size: size, weight: .semibold, design: .serif).italic()
        case .condensed:
            return .system(size: size, weight: .heavy).width(.condensed)
        case .wideLight:
            return .system(size: size, weight: .light)
        case .heavy:
            return .system(size: size, weight: .black, design: .rounded)
        }
    }

    func tracking(forSize size: CGFloat) -> CGFloat {
        switch self {
        case .wideLight: return size * 0.18
        case .serif: return size * 0.04
        case .heavy: return size * 0.01
        default: return 0
        }
    }
}

/// 小尺寸 logo（添加页公司列表用）：白底圆角块内 contain，没有时首字母。
struct StoreLogoView: View {
    let storeName: String
    let domain: String
    let colorHex: String
    var width: CGFloat = 44
    var height: CGFloat = 32
    var cornerRadius: CGFloat = 8
    var autoDownload: Bool = true

    @ObservedObject private var logos = LogoStore.shared

    var body: some View {
        let style = logos.style(for: domain, brandColorHex: colorHex)
        ZStack {
            // 与卡面一致：同色背景铺满，logo 融合一体，不用白色方块牌
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(style.background)
                .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1))
            if let image = logos.cachedImage(for: domain),
               image.pixelWidth >= 64 {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .padding(style.hasTransparency ? 3 : 0)
            } else {
                Text(String(storeName.prefix(1)).uppercased())
                    .font(.subheadline.bold())
                    .foregroundStyle(style.isDarkBackground ? .white : Color(hex: colorHex))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task { if autoDownload { logos.ensureLogo(domain: domain) } }
    }
}
