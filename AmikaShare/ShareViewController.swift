// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// "Share to Amika" (docs/briefs/hands-more.md step 5): the share sheet's Amika. It takes one photo, one link or some
// text (in that order of preference), leaves it in the App Group's inbox (AmikaCore ShareInbox: the photo, then its
// JSON) and says it is waiting for her. It cannot open the app or reach her mind: the app takes the item when it next
// comes to the front (PhoneShare.swift), where AGENT.md's share.receive, Look and the untrusted-data rules apply.
// Nothing here goes over the network; nothing is logged but the outcome's kind.
// NOT MEASURED: the share sheet on a real iPhone, and how large a photo another app hands over.
import AmikaCore
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    /// The longest side of the photo she gets: enough for her Look, well under ShareInbox.maxPhotoBytes.
    static let photoSide: CGFloat = 2048

    private let label = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.text = "Sending to Amika…"
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        Task { @MainActor in
            let line = await Self.send(providers)
            label.text = line
            AmikaLog.app.info("share: \(line == ShareInbox.sentLine ? "sent" : "not sent", privacy: .public)")
            try? await Task.sleep(for: .seconds(1.2))
            extensionContext?.completeRequest(returningItems: nil)
        }
    }

    /// Reads the first photo, else link, else text, and leaves it in the inbox. Her line for the sheet.
    @MainActor
    static func send(_ providers: [NSItemProvider]) async -> String {
        guard let group = PetStore.groupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            return ShareInbox.failedLine
        }
        let folder = container.appendingPathComponent(ShareInbox.folderName, isDirectory: true)
        var item: SharedItem?
        var photo: Data?
        if let p = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }),
           let data = await load(p, .image), let jpeg = jpeg(data) {
            item = ShareInbox.item(text: nil, link: nil, photo: true, now: Date())
            photo = jpeg
        } else if let p = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.url.identifier) }),
                  let url = await loadURL(p), url.scheme?.lowercased().hasPrefix("http") == true {
            item = ShareInbox.item(text: nil, link: url, photo: false, now: Date())
        } else if let p = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }),
                  let data = await load(p, .plainText) {
            item = ShareInbox.item(text: String(decoding: data, as: UTF8.self), link: nil, photo: false, now: Date())
        }
        guard let item else { return ShareInbox.nothingLine }
        do {
            try ShareInbox.write(item, photo: photo, to: folder)
            return ShareInbox.sentLine
        } catch {
            return ShareInbox.failedLine
        }
    }

    /// The photo as a JPEG no larger than `photoSide` on its longest side.
    static func jpeg(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = longest > photoSide ? photoSide / longest : 1
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return drawn.jpegData(compressionQuality: 0.8)
    }

    private static func load(_ provider: NSItemProvider, _ type: UTType) async -> Data? {
        await withCheckedContinuation { (done: CheckedContinuation<Data?, Never>) in
            _ = provider.loadDataRepresentation(for: type) { @Sendable data, _ in done.resume(returning: data) }
        }
    }

    private static func loadURL(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { (done: CheckedContinuation<URL?, Never>) in
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in done.resume(returning: url) }
        }
    }
}
