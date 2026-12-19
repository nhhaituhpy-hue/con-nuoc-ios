import Foundation
import SwiftData
import UIKit

struct SavedCatchImage: Sendable {
    let imageFileName: String
    let thumbnailFileName: String
    let fullData: Data
    let thumbData: Data
}

/// Stores catch photos permanently in Documents/CatchPhotos with paired fast thumbnails
/// AND hydrates seamlessly from SwiftData external storage (iCloud CloudKit / Peer Sync).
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

    /// Saves a UIImage as both resized full-resolution JPEG and square thumbnail JPEG,
    /// returning both filenames and compressed Data for iCloud/Peer sync.
    func saveCatchImageWithData(_ image: UIImage) -> SavedCatchImage? {
        ensureDirectoryExists()
        let baseID = UUID().uuidString
        let fullName = "\(baseID)_full.jpg"
        let thumbName = "\(baseID)_thumb.jpg"

        let normalized = image.resizedToMaxDimension(1600)
        let thumbnail = image.squareThumbnail(size: 360)

        guard
            let fullData = normalized.jpegData(compressionQuality: 0.80),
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
            return SavedCatchImage(
                imageFileName: fullName,
                thumbnailFileName: thumbName,
                fullData: fullData,
                thumbData: thumbData
            )
        } catch {
            return nil
        }
    }

    /// Backwards-compatible convenience wrapper.
    func saveCatchImage(_ image: UIImage) -> (imageFileName: String, thumbnailFileName: String)? {
        guard let saved = saveCatchImageWithData(image) else { return nil }
        return (saved.imageFileName, saved.thumbnailFileName)
    }

    func writeRawFileData(_ data: Data, named fileName: String) {
        guard !fileName.isEmpty else { return }
        ensureDirectoryExists()
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        try? data.write(to: url, options: [.atomic])
    }

    func readRawFileData(named fileName: String) -> Data? {
        guard !fileName.isEmpty else { return nil }
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        return try? Data(contentsOf: url)
    }

    func loadThumbnail(named fileName: String) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        if let cached = thumbCache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        thumbCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    func loadFullImage(named fileName: String) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        if let cached = fullCache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = photosDirectoryURL.appendingPathComponent(fileName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        fullCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    /// Unified thumbnail loader: checks memory cache -> local file -> synced SwiftData external storage.
    @MainActor
    func loadThumbnail(for photo: CatchPhoto) -> UIImage? {
        let key = photo.thumbnailFileName.isEmpty ? "\(photo.id.uuidString)_thumb.jpg" : photo.thumbnailFileName
        if let cached = thumbCache.object(forKey: key as NSString) {
            return cached
        }
        if !photo.thumbnailFileName.isEmpty, let diskImg = loadThumbnail(named: photo.thumbnailFileName) {
            return diskImg
        }
        if let data = photo.thumbnailData, let img = UIImage(data: data) {
            thumbCache.setObject(img, forKey: key as NSString)
            if !photo.thumbnailFileName.isEmpty {
                writeRawFileData(data, named: photo.thumbnailFileName)
            }
            return img
        }
        if let fullImg = loadFullImage(for: photo) {
            let thumb = fullImg.squareThumbnail(size: 360)
            thumbCache.setObject(thumb, forKey: key as NSString)
            return thumb
        }
        return nil
    }

    /// Unified full-image loader: checks memory cache -> local file -> synced SwiftData external storage.
    @MainActor
    func loadFullImage(for photo: CatchPhoto) -> UIImage? {
        let key = photo.imageFileName.isEmpty ? "\(photo.id.uuidString)_full.jpg" : photo.imageFileName
        if let cached = fullCache.object(forKey: key as NSString) {
            return cached
        }
        if !photo.imageFileName.isEmpty, let diskImg = loadFullImage(named: photo.imageFileName) {
            return diskImg
        }
        if let data = photo.imageData, let img = UIImage(data: data) {
            fullCache.setObject(img, forKey: key as NSString)
            if !photo.imageFileName.isEmpty {
                writeRawFileData(data, named: photo.imageFileName)
            }
            return img
        }
        return nil
    }

    /// Populates `imageData` / `thumbnailData` on existing CatchPhoto records saved in earlier app versions
    /// so previously captured photos on iPad/iPhone sync cleanly to the other device.
    @MainActor
    func backfillMissingBinaryData(in context: ModelContext) {
        let descriptor = FetchDescriptor<CatchPhoto>()
        guard let allPhotos = try? context.fetch(descriptor) else { return }
        var didChange = false

        for photo in allPhotos {
            if photo.thumbnailData == nil, !photo.thumbnailFileName.isEmpty {
                if let diskData = readRawFileData(named: photo.thumbnailFileName) {
                    photo.thumbnailData = diskData
                    didChange = true
                }
            }
            if photo.imageData == nil, !photo.imageFileName.isEmpty {
                if let diskData = readRawFileData(named: photo.imageFileName) {
                    // Re-compress oversized legacy photos for fast peer/iCloud transfer
                    if diskData.count > 900_000, let img = UIImage(data: diskData),
                       let optimized = img.resizedToMaxDimension(1600).jpegData(compressionQuality: 0.80) {
                        photo.imageData = optimized
                    } else {
                        photo.imageData = diskData
                    }
                    didChange = true
                }
            }
            // Conversely, if synced from CloudKit/Peer with binary Data but missing local cache files, materialize them
            if let tData = photo.thumbnailData, !photo.thumbnailFileName.isEmpty,
               readRawFileData(named: photo.thumbnailFileName) == nil {
                writeRawFileData(tData, named: photo.thumbnailFileName)
            }
            if let fData = photo.imageData, !photo.imageFileName.isEmpty,
               readRawFileData(named: photo.imageFileName) == nil {
                writeRawFileData(fData, named: photo.imageFileName)
            }
        }

        if didChange {
            try? context.save()
        }
    }

    func deletePhotoFiles(imageFileName: String, thumbnailFileName: String) {
        if !imageFileName.isEmpty {
            fullCache.removeObject(forKey: imageFileName as NSString)
            try? fileManager.removeItem(at: photosDirectoryURL.appendingPathComponent(imageFileName))
        }
        if !thumbnailFileName.isEmpty {
            thumbCache.removeObject(forKey: thumbnailFileName as NSString)
            try? fileManager.removeItem(at: photosDirectoryURL.appendingPathComponent(thumbnailFileName))
        }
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
