import SwiftUI
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers
import AVFoundation

/// Photos and videos you add to posts, kept as files in the app's own folder.
/// Blocks store only the file name, so saved posts stay small.
enum MediaStore {
    static let folder: URL = {
        let url = URL.documentsDirectory.appending(path: "media", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func url(for file: String) -> URL { folder.appending(path: file) }

    static func remove(_ file: String) {
        try? FileManager.default.removeItem(at: url(for: file))
    }

    /// Loads a picked photo, scales it to a sensible size and saves it as JPEG.
    /// Returns the file name and the photo's aspect ratio (width / height).
    static func savePhoto(from item: PhotosPickerItem) async -> (file: String, aspect: CGFloat)? {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return nil }
        let scaled = image.scaledToFit(maxSide: 2048)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.85) else { return nil }
        let file = UUID().uuidString + ".jpg"
        do {
            try jpeg.write(to: url(for: file), options: .atomic)
        } catch {
            return nil
        }
        return (file, scaled.size.width / max(scaled.size.height, 1))
    }

    /// Copies a picked video into the media folder.
    static func saveVideo(from item: PhotosPickerItem) async -> (file: String, aspect: CGFloat)? {
        guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else { return nil }
        let asset = AVURLAsset(url: movie.url)
        var aspect: CGFloat = 16 / 9
        if let track = try? await asset.loadTracks(withMediaType: .video).first,
           let loaded = try? await track.load(.naturalSize, .preferredTransform) {
            let shown = loaded.0.applying(loaded.1)
            aspect = abs(shown.width) / max(abs(shown.height), 1)
        }
        return (movie.url.lastPathComponent, aspect)
    }

    /// A still from the start of a video, for the board and feed cards.
    static func thumbnail(for url: URL) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 900, height: 900)
        guard let result = try? await generator.image(at: .zero) else { return nil }
        return UIImage(cgImage: result.image)
    }
}

/// Receives a video from the photo picker and moves it into the media folder.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = MediaStore.url(for: UUID().uuidString + "." + ext)
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedMovie(url: destination)
        }
    }
}

extension UIImage {
    func scaledToFit(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

/// Whose post a block belongs to, so a friend's photo can be fetched from the server.
private struct MediaOwnerKey: EnvironmentKey {
    static let defaultValue: UUID? = nil
}

/// Fetches a file from someone's media folder onto the phone. Returns true once it's there.
private struct MediaFetcherKey: EnvironmentKey {
    static let defaultValue: (@MainActor (String, UUID) async -> Bool)? = nil
}

extension EnvironmentValues {
    var mediaOwner: UUID? {
        get { self[MediaOwnerKey.self] }
        set { self[MediaOwnerKey.self] = newValue }
    }

    var mediaFetcher: (@MainActor (String, UUID) async -> Bool)? {
        get { self[MediaFetcherKey.self] }
        set { self[MediaFetcherKey.self] = newValue }
    }
}

/// Shows a block's photo or video still, or its placeholder tone while loading.
struct MediaImage: View {
    let block: Block
    @Environment(\.mediaOwner) private var owner
    @Environment(\.mediaFetcher) private var fetcher
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(block.placeholder)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            }
        }
        .clipped()
        .task(id: block.mediaFile) {
            guard let file = block.mediaFile, let url = block.mediaURL else { image = nil; return }
            if !FileManager.default.fileExists(atPath: url.path), let owner, let fetcher {
                guard await fetcher(file, owner) else { return }
            }
            let loaded: UIImage?
            if block.kind == .video {
                loaded = await MediaStore.thumbnail(for: url)
            } else {
                loaded = await Task.detached(priority: .userInitiated) {
                    UIImage(contentsOfFile: url.path)?.preparingForDisplay()
                }.value
            }
            withAnimation(.easeOut(duration: 0.2)) { image = loaded }
        }
    }
}
