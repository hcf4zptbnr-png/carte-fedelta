import UIKit
import CoreImage.CIFilterBuiltins

enum BarcodeImage {
    static func make(number: String, kind: BarcodeKind) -> UIImage? {
        let value = number.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        switch kind {
        case .ean13:
            if let img = eanImage(digits: value, is13: true) { return img }
            return code128(value)
        case .ean8:
            if let img = eanImage(digits: value, is13: false) { return img }
            return code128(value)
        case .qr:
            return ciImage(filterName: "CIQRCodeGenerator", value: value, correction: "M")
        case .pdf417:
            return ciImage(filterName: "CIPDF417BarcodeGenerator", value: value)
        case .aztec:
            return ciImage(filterName: "CIAztecCodeGenerator", value: value, correction: "23")
        case .dataMatrix, .code39, .itf14, .upce, .code128:
            // 系统没有这些码的生成器时，用 Code 128 编码相同内容，
            // 收银扫描枪读到的是同一串卡号。
            return code128(value)
        }
    }

    private static func code128(_ value: String) -> UIImage? {
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = Data(value.utf8)
        filter.quietSpace = 10
        guard let output = filter.outputImage else { return nil }
        return render(output, scaleX: 4, scaleY: 6)
    }

    private static func ciImage(filterName: String, value: String, correction: String? = nil) -> UIImage? {
        guard let filter = CIFilter(name: filterName) else { return nil }
        filter.setValue(Data(value.utf8), forKey: "inputMessage")
        if let correction {
            filter.setValue(correction, forKey: "inputCorrectionLevel")
        }
        guard let output = filter.outputImage else { return nil }
        return render(output, scaleX: 10, scaleY: 10)
    }

    private static func render(_ image: CIImage, scaleX: CGFloat, scaleY: CGFloat) -> UIImage? {
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: - EAN-13 / EAN-8 手工绘制，保证收银台能按原码制扫描

    private static let lCodes = ["0001101","0011001","0010011","0111101","0100011",
                                 "0110001","0101111","0111011","0110111","0001011"]
    private static let gCodes = ["0100111","0110011","0011011","0100001","0011101",
                                 "0111001","0000101","0010001","0001001","0010111"]
    private static let rCodes = ["1110010","1100110","1101100","1000010","1011100",
                                 "1001110","1010000","1000100","1001000","1110100"]
    private static let parity: [String] = ["LLLLLL","LLGLGG","LLGGLG","LLGGGL","LGLLGG",
                                           "LGGLLG","LGGGLL","LGLGLG","LGLGGL","LGGLGL"]

    private static func eanImage(digits raw: String, is13: Bool) -> UIImage? {
        let digits = raw.filter { $0.isNumber }
        let expected = is13 ? 13 : 8
        guard digits.count == expected else { return nil }
        let nums = digits.compactMap { Int(String($0)) }
        guard nums.count == expected else { return nil }

        var pattern = "101"
        if is13 {
            let p = Array(parity[nums[0]])
            for i in 1...6 {
                pattern += (p[i - 1] == "L" ? lCodes[nums[i]] : gCodes[nums[i]])
            }
            pattern += "01010"
            for i in 7...12 { pattern += rCodes[nums[i]] }
        } else {
            for i in 0...3 { pattern += lCodes[nums[i]] }
            pattern += "01010"
            for i in 4...7 { pattern += rCodes[nums[i]] }
        }
        pattern += "101"

        let moduleWidth: CGFloat = 4
        let quiet: CGFloat = 40
        let width = CGFloat(pattern.count) * moduleWidth + quiet * 2
        let height: CGFloat = 220
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            UIColor.black.setFill()
            for (i, bit) in pattern.enumerated() where bit == "1" {
                let x = quiet + CGFloat(i) * moduleWidth
                ctx.fill(CGRect(x: x, y: 10, width: moduleWidth, height: height - 20))
            }
        }
    }
}
