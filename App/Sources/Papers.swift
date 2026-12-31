import SwiftUI
import PhotosUI
import QuickLook
import ImageIO
import UniformTypeIdentifiers
import GarageCore
#if os(iOS)
import VisionKit
import UIKit
#endif

/// Making a photo small enough to keep: at most 2400 points on its long side, as a JPEG.
enum PaperImage {
    static func shrunk(_ bytes: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 2400]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
    /// The biggest PDF kept as it is (25 MB).
    static let mostBytes = 25_000_000
}

/// The papers of a visit inside its form: the list (tap to read, Remove), and the buttons that add one.
struct PapersEditor: View {
    @Binding var papers: [Paper]
    /// Files added on this page, so Cancel can take them away again.
    @Binding var added: [String]
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var picked: PhotosPickerItem?
    @State private var importing = false
    @State private var scanning = false
    /// A paper is being read or kept right now: the page holds its Save until it is there.
    @Binding var busy: Bool
    /// Given: every paper added is also read, and what it says (day, amount, workshop) is handed over.
    var onRead: ((Invoice.Found) -> Void)?
    @State private var message: String?
    @State private var preview: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.gap) {
            ForEach(papers) { paper in
                HStack(spacing: 8) {
                    Button { open(paper) } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: paper.isPDF ? "doc.text.fill" : "photo.fill", colour: Theme.papers, size: 32)
                            Text(paper.title.isEmpty ? (paper.isPDF ? "PDF" : "Photo") : paper.title).font(.body).foregroundStyle(.primary).lineLimit(1)
                            Spacer(minLength: 4)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("paper-open-\(paper.file)")
                    Button("Remove") { papers.removeAll { $0.file == paper.file } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme)).buttonStyle(.plain)
                        .accessibilityIdentifier("paper-remove-\(paper.file)")
                }
            }
            HStack(spacing: Theme.gap) {
                #if os(iOS)
                if VNDocumentCameraViewController.isSupported {
                    Button { scanning = true } label: { Label("Scan", systemImage: "doc.viewfinder") }
                        .buttonStyle(FullButtonStyle(colour: Theme.hue(Paint.steelBlue))).accessibilityIdentifier("paper-scan")
                }
                #endif
                PhotosPicker(selection: $picked, matching: .images) { Label("Photo", systemImage: "photo") }
                    .buttonStyle(FullButtonStyle(colour: Theme.hue(Paint.gold))).accessibilityIdentifier("paper-photo")
                Button { importing = true } label: { Label("File", systemImage: "folder") }
                    .buttonStyle(FullButtonStyle(colour: Theme.hue(Paint.copper))).accessibilityIdentifier("paper-file")
            }
            .disabled(busy)
            if busy { Text(onRead == nil ? "Keeping the paper …" : "Keeping and reading the paper …").font(.footnote).foregroundStyle(.secondary) }
            if let message { Text(message).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("paper-message") }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task {
                busy = true; defer { busy = false }
                guard let raw = try? await item.loadTransferable(type: Data.self), let small = PaperImage.shrunk(raw) else { message = "That photo could not be read."; return }
                await keep(small, ext: "jpg", title: "")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
            guard case .success(let url) = result else { message = "That file could not be opened."; return }
            Task {
                busy = true; defer { busy = false }
                let isPDF = url.pathExtension.lowercased() == "pdf"
                // Size first, and the reading away from the screen's thread: a huge file must not freeze the form.
                let read: (raw: Data?, tooBig: Bool) = await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                    if size > (isPDF ? PaperImage.mostBytes : 4 * PaperImage.mostBytes) { return (nil, true) }
                    return (try? Data(contentsOf: url), false)
                }.value
                if read.tooBig { message = isPDF ? "That PDF is bigger than 25 MB. Keep a smaller one." : "That picture is too big to keep."; return }
                guard let raw = read.raw else { message = "That file could not be read."; return }
                if isPDF {
                    guard raw.count <= PaperImage.mostBytes else { message = "That PDF is bigger than 25 MB. Keep a smaller one."; return }
                    await keep(raw, ext: "pdf", title: url.lastPathComponent)
                } else if let small = PaperImage.shrunk(raw) {
                    await keep(small, ext: "jpg", title: url.deletingPathExtension().lastPathComponent + ".jpg")
                } else { message = "That file is neither a picture nor a PDF." }
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $scanning) {
            DocumentScanner { pdf in
                scanning = false
                guard let pdf else { return }
                Task { busy = true; defer { busy = false }; await keep(pdf, ext: "pdf", title: "Scan.pdf") }
            }
            .ignoresSafeArea()
        }
        #endif
        .quickLookPreview($preview)
    }

    private func keep(_ bytes: Data, ext: String, title: String) async {
        guard let paper = await store.addPaper(bytes, ext: ext, title: title) else {
            message = "The paper could not be kept. Check the storage on this \(Device.word) and try again."
            return
        }
        message = nil
        papers.append(paper); added.append(paper.file)
        guard let onRead else { return }
        let lines = await InvoiceText.lines(bytes, isPDF: ext == "pdf")
        let found = Invoice.read(lines, known: Garage.workshopRows(store.data).map(\.name))
        if found.isEmpty { message = "The paper is kept. Nothing on it could be read, so type the visit yourself." } else { onRead(found) }
    }

    private func open(_ paper: Paper) {
        message = "Fetching the paper …"
        Task {
            switch await store.paperOnDevice(paper) {
            case .here(let url): message = nil; preview = url
            case .notYet: message = "This paper is not on this \(Device.word) yet. It comes by itself once iCloud has it."
            case .gone: message = "This paper's file is not here, and iCloud does not show it either. It may still be on the device that added it; open the app there."
            }
        }
    }
}

#if os(iOS)
/// The iPhone's and iPad's own document scanner; hands back the pages as one PDF (nil when cancelled).
struct DocumentScanner: UIViewControllerRepresentable {
    var done: (Data?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let c = VNDocumentCameraViewController()
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: (Data?) -> Void
        init(done: @escaping (Data?) -> Void) { self.done = done }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { done(nil) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { done(nil) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard scan.pageCount > 0 else { done(nil); return }
            // A4 pages, each scan fitted inside, as JPEG so the file stays small.
            let page = CGRect(x: 0, y: 0, width: 595, height: 842)
            let pdf = UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
                for i in 0..<scan.pageCount {
                    ctx.beginPage()
                    let image = scan.imageOfPage(at: i)
                    let small = image.jpegData(compressionQuality: 0.6).flatMap(UIImage.init(data:)) ?? image
                    let scale = min(page.width / max(1, small.size.width), page.height / max(1, small.size.height))
                    let size = CGSize(width: small.size.width * scale, height: small.size.height * scale)
                    small.draw(in: CGRect(x: (page.width - size.width) / 2, y: (page.height - size.height) / 2, width: size.width, height: size.height))
                }
            }
            done(pdf)
        }
    }
}
#endif
