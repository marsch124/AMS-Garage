import Foundation
import Vision
import PDFKit
import ImageIO
import CoreGraphics

/// The lines of text on a paper (a photo, a scan or a PDF), read on the device. GarageCore's `Invoice` then looks
/// for the day, the amount and the workshop in them.
enum InvoiceText {
    static func lines(_ bytes: Data, isPDF: Bool) async -> [String] {
        await Task.detached(priority: .userInitiated) { isPDF ? pdf(bytes) : picture(bytes) }.value
    }

    private static func picture(_ bytes: Data) -> [String] {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return [] }
        return recognise(image)
    }

    /// The first two pages: their own text when the PDF has some, else read from a picture of the page (a scan).
    private static func pdf(_ bytes: Data) -> [String] {
        guard let doc = PDFDocument(data: bytes) else { return [] }
        var out: [String] = []
        for i in 0..<min(2, doc.pageCount) {
            guard let page = doc.page(at: i) else { continue }
            let own = (page.string ?? "").split(whereSeparator: \.isNewline).map(String.init)
            if own.joined().filter(\.isLetter).count > 40 { out += own } else if let image = image(of: page) { out += recognise(image) }
        }
        return out
    }

    private static func image(of page: PDFPage) -> CGImage? {
        let box = page.bounds(for: .mediaBox)
        guard box.width > 1, box.height > 1 else { return nil }
        let scale = 2000 / max(box.width, box.height)
        guard let ctx = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: box.width * scale, height: box.height * scale))
        ctx.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: ctx)
        return ctx.makeImage()
    }

    /// The text of a picture, row by row from the top: pieces at the same height are one line, left to right
    /// (so "Att betala" and its amount at the far right read as one line).
    private static func recognise(_ image: CGImage) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let wanted = ["sv-SE", "en-US"]
        if let can = try? request.supportedRecognitionLanguages() {
            let have = wanted.filter(can.contains)
            if !have.isEmpty { request.recognitionLanguages = have }
        }
        guard (try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])) != nil else { return [] }
        let pieces = (request.results ?? []).compactMap { o in o.topCandidates(1).first.map { (text: $0.string, box: o.boundingBox) } }
            .sorted { $0.box.midY > $1.box.midY }
        var rows: [[(text: String, box: CGRect)]] = []
        for p in pieces {
            if let last = rows.last?.last, abs(last.box.midY - p.box.midY) < max(last.box.height, p.box.height) * 0.6 { rows[rows.count - 1].append(p) }
            else { rows.append([p]) }
        }
        return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ") }
    }
}
