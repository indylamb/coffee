import SwiftUI

/// Reader mode: the post laid out exactly as its author arranged it on the board.
struct ReaderView: View {
    let post: Post
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SmallCapsLabel(post.author.name)
                Text(post.title)
                    .font(CoffeeFont.postTitle)
                    .foregroundStyle(Color.ink)
                    .padding(.bottom, 8)
                BoardView(blocks: post.blocks, textFont: CoffeeFont.reading)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.icon)
                    .accessibilityLabel("Back")
                Spacer()
            }
            .padding(.horizontal, 8)
            .background(Color.paper)
        }
        .background(Color.paper)
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.mediaOwner, post.author.id)
    }
}

/// Read-only rendering of a board of blocks.
struct BoardView: View {
    let blocks: [Block]
    var textFont: Font = CoffeeFont.body

    var body: some View {
        GeometryReader { geo in
            let col = geo.size.width / CGFloat(BoardLayout.columns)
            ZStack(alignment: .topLeading) {
                ForEach(blocks) { block in
                    BlockContent(block: block, textFont: textFont, editable: false, text: .constant(block.text))
                        .frame(width: col * CGFloat(block.w) - 6, height: BoardLayout.rowHeight * CGFloat(block.h) - 6)
                        .offset(x: col * CGFloat(block.x), y: BoardLayout.rowHeight * CGFloat(block.y))
                }
            }
        }
        .frame(height: BoardLayout.rowHeight * CGFloat(BoardLayout.bottom(of: blocks)))
    }
}
