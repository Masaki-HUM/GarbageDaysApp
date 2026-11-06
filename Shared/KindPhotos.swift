import UIKit

/// Photos the user picked as garbage kind icons, kept in the App Group so the widget
/// can show them too: the cropped square icon, plus the whole photo for re-cropping later.
enum KindPhotos {
    private static var cache: [String: UIImage] = [:]

    private static var oldFolder: URL {
        URL.applicationSupportDirectory.appending(path: "KindPhotos", directoryHint: .isDirectory)
    }

    private static var folder: URL {
        SharedStorage.containerURL?.appending(path: "KindPhotos", directoryHint: .isDirectory) ?? oldFolder
    }

    /// Moves photos saved before they lived in the App Group.
    static func migrateToSharedFolder() {
        let fm = FileManager.default
        guard folder != oldFolder,
              let files = try? fm.contentsOfDirectory(at: oldFolder, includingPropertiesForKeys: nil) else { return }
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        for file in files {
            let target = folder.appending(path: file.lastPathComponent)
            if !fm.fileExists(atPath: target.path) { try? fm.moveItem(at: file, to: target) }
        }
        try? fm.removeItem(at: oldFolder)
    }

    private static func fileURL(_ kindID: String) -> URL {
        folder.appending(path: "\(kindID).jpg")
    }

    private static func originalURL(_ kindID: String) -> URL {
        folder.appending(path: "\(kindID)-original.jpg")
    }

    static func image(for kind: GarbageKind) -> UIImage? {
        guard let version = kind.photoVersion else { return nil }
        let key = "\(kind.id)-\(version)"
        if let cached = cache[key] { return cached }
        guard let image = UIImage(contentsOfFile: fileURL(kind.id).path) else { return nil }
        cache[key] = image
        return image
    }

    /// The whole photo the icon was cropped from (nil for photos saved before cropping existed).
    static func original(for kind: GarbageKind) -> UIImage? {
        guard kind.photoVersion != nil else { return nil }
        return UIImage(contentsOfFile: originalURL(kind.id).path)
    }

    /// Writes the icon (and the photo it came from) and returns the version to store on the kind.
    static func save(_ image: UIImage, original: UIImage?, for kindID: String) -> Int? {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: fileURL(kindID), options: .atomic)
            if let originalData = original?.jpegData(compressionQuality: 0.85) {
                try originalData.write(to: originalURL(kindID), options: .atomic)
            }
        } catch {
            return nil
        }
        let version = Int(Date.now.timeIntervalSince1970 * 1000)
        cache["\(kindID)-\(version)"] = image
        return version
    }

    static func delete(for kindID: String) {
        try? FileManager.default.removeItem(at: fileURL(kindID))
        try? FileManager.default.removeItem(at: originalURL(kindID))
    }

    /// Decodes a picked photo upright, no larger than `maxSide` on its long edge.
    static func downscaled(from data: Data, maxSide: CGFloat = 1600) -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// The square `crop` (in the image's points) scaled to a `side`×`side` icon.
    static func cropped(_ image: UIImage, to crop: CGRect, side: CGFloat = 256) -> UIImage {
        let scale = side / crop.width
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: -crop.minX * scale, y: -crop.minY * scale,
                                  width: image.size.width * scale, height: image.size.height * scale))
        }
    }
}
