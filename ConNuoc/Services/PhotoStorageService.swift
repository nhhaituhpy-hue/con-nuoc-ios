import Foundation
import UIKit

/// Stores catch photos permanently in Documents/CatchPhotos with paired fast thumbnails.
final class PhotoStorageService: @unchecked Sendable {
    static let shared = PhotoStorageService()

    private let fileManager = FileManager.default
    private let thumbCache = NSCache<NSString, UIImage>()
    private let fullCache = NSCache<NSString, UIImage>()

    private init() {
        thumbCache.countLimit = 180
        fullCache.countLimit = 24
        ensureDirectoryExists()
    }

    var photosDirectoryURL: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return docs.appendingPathComponent("CatchPhotos", isDirectory: true)
    }

    private func ensureDirectoryExists() {
        if !fileManager.fileExists(atPath: photosDirectoryURL.path) {
            try? fileManager.createDirectory(at: photosDirectoryURL, withIntermediateDirectories: true)
        }
    }

    /// Saves a UIImage as both resized full-resolution JPEG and square thumbnail JPEG.
    func saveCatchImage(_ image: UIImage) -> (imageFileName: String, thumbnailFileName: String)? {
        ensureDirectoryExists()
        let baseID = UUID().uuidString
        let fullName = "\(baseID)_full.jpg"
        let thumbName = "\(baseID)_thumb.jpg"

        let normalized = image.resizedToMaxDimension(2048)
        let thumbnail = image.squareThumbnail(size: 360)

        guard
            let fullData = normalized.jpegData(compressionQuality: 0.85),
            let thumbData = thumbnail.jpegData(compressionQuality: 0.78)
        else {
            return nil
        }

        let fullURL = photosDirectoryURL.appendingPathComponent(fullName)
        let thumbURL = photosDirectoryURL.appendingPathComponent(thumbName)

        do {
            try fullData.write(to: fullURL, options: [.atomic])
            try thumbData.write(to: thumbURL, options: [.atomic])
            fullCache.setObject(normalized, forKey: fullName as NSString)
            thumbCache.setObject(thumbnail, forKey: thumbName as NSString)
            return (fullName, thumbName)
        } catch {
            return nil
        }
    }

    func loadThumbnail(named fileName: String) -> UIImage? {
        if let cached = thumbCache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        thumbCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    func loadFullImage(named fileName: String) -> UIImage? {
        if let cached = fullCache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        fullCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    func deletePhotoFiles(imageFileName: String, thumbnailFileName: String) {
        fullCache.removeObject(forKey: imageFileName as NSString)
        thumbCache.removeObject(forKey: thumbnailFileName as NSString)
        try? fileManager.removeItem(at: photosDirectoryURL.appendingPathComponent(imageFileName))
        try? fileManager.removeItem(at: photosDirectoryURL.appendingPathComponent(thumbnailFileName))
    }
}

private extension UIImage {
    func resizedToMaxDimension(_ maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let ratio = maxSide / longest
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            self.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    func squareThumbnail(size targetSide: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: targetSide, height: targetSide))
        return renderer.image { _ in
            let scale = max(targetSide / size.width, targetSide / size.height)
            let drawWidth = size.width * scale
            let drawHeight = size.height * scale
            let x = (targetSide - drawWidth) / 2.0
            let y = (targetSide - drawHeight) / 2.0
            self.draw(in: CGRect(x: x, y: y, width: drawWidth, height: drawHeight))
        }
    }
}
