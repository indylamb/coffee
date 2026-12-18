import SwiftUI
import AVKit

/// What one block looks like, in the reader and on the composer board.
struct BlockContent: View {
    let block: Block
    var textFont: Font = CoffeeFont.body
    var editable: Bool
    @Binding var text: String
    @State private var playing = false

    var body: some View {
        switch block.kind {
        case .text:
            if editable {
                TextField("Body", text: $text, axis: .vertical)
                    .font(textFont)
                    .foregroundStyle(Color.ink)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                Text(block.text)
                    .font(textFont)
                    .foregroundStyle(Color.ink)
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

        case .photo:
            MediaImage(block: block)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .accessibilityLabel("Photo")

        case .video:
            MediaImage(block: block)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay {
                    if editable {
                        PlayBadge()
                    } else {
                        Button { playing = true } label: { PlayBadge() }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Play video")
                    }
                }
                .fullScreenCover(isPresented: $playing) {
                    if let url = block.mediaURL {
                        VideoPlayerScreen(url: url)
                    }
                }

        case .audio:
            AudioStrip(duration: block.text)

        case .note:
            HStack(alignment: .top, spacing: 8) {
                Rectangle().fill(Color.ink).frame(width: 1.5)
                Group {
                    if editable {
                        TextField("a note", text: $text, axis: .vertical)
                    } else {
                        Text(block.text)
                    }
                }
                .font(CoffeeFont.newsreader(15))
                .foregroundStyle(Color(hex: 0x4A3F35))
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

        case .arrow:
            ArrowShape()
                .stroke(Color.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .padding(4)
                .accessibilityHidden(true)
        }
    }
}

/// Play button, a quiet waveform and the length.
struct AudioStrip: View {
    let duration: String
    private let bars: [CGFloat] = [6, 10, 14, 8, 18, 12, 7, 16, 10, 13, 6, 15, 9, 12, 7, 5]

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color.ink)
                .frame(width: 28, height: 28)
                .overlay { Image(systemName: "play.fill").font(.system(size: 11)).foregroundStyle(Color.paper).offset(x: 1) }
            HStack(spacing: 3) {
                ForEach(bars.indices, id: \.self) { i in
                    Capsule().fill(Color.coffee.opacity(0.7)).frame(width: 3, height: bars[i])
                }
            }
            Spacer(minLength: 4)
            Text(duration).font(CoffeeFont.newsreader(13)).foregroundStyle(Color.inkSoft)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Voice note, \(duration)")
    }
}

/// A small hand-placed arrow curving down to the left, like a margin note pointing at a photo.
struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let start = CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.15)
        let end = CGPoint(x: rect.minX + rect.width * 0.1, y: rect.maxY - rect.height * 0.1)
        p.move(to: start)
        p.addQuadCurve(to: end, control: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.minY + rect.height * 0.2))
        p.move(to: end)
        p.addLine(to: CGPoint(x: end.x + rect.width * 0.32, y: end.y - rect.height * 0.04))
        p.move(to: end)
        p.addLine(to: CGPoint(x: end.x - rect.width * 0.02, y: end.y - rect.height * 0.22))
        return p
    }
}

/// Full-screen playback with a quiet close button.
struct VideoPlayerScreen: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if let player {
                VideoPlayer(player: player).ignoresSafeArea()
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Close")
            .padding(8)
        }
        .onAppear {
            let player = AVPlayer(url: url)
            self.player = player
            player.play()
        }
        .onDisappear { player?.pause() }
    }
}
