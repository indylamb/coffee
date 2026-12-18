import SwiftUI

/// The composer: a calm page to write on. Title, then a free-placement board.
/// One + button adds blocks (tap to open, or hold and slide to a block and let go).
/// Save, top right, leads to the Ready to share step. Drafts save on their own.
struct ComposeView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var post: Post
    @State private var selected: Block.ID?
    @State private var showingShare = false

    // + menu
    @State private var fanOpen = false
    @State private var hovered: Block.Kind?
    @State private var optionFrames: [Block.Kind: CGRect] = [:]

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        SmallCapsLabel(post.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        TextField("Title", text: $post.title, axis: .vertical)
                            .font(CoffeeFont.postTitle)
                            .foregroundStyle(Color.ink)
                            .padding(.bottom, 12)
                        EditableBoard(blocks: $post.blocks, selected: $selected)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 140)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(DotGrid())
                .onTapGesture { selected = nil }

                if fanOpen {
                    Color.paper.opacity(0.55)
                        .ignoresSafeArea()
                        .onTapGesture { closeFan() }
                    fan
                        .padding(.bottom, 92)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                plusButton.padding(.bottom, 24)
            }
            .coordinateSpace(name: "compose")
            .onPreferenceChange(OptionFrameKey.self) { optionFrames = $0 }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .background(Color.paper)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showingShare) {
                ShareView(post: post) { dismiss() }
            }
            .onChange(of: post) { _, newValue in store.saveDraft(newValue) }
        }
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: { Image(systemName: "chevron.left") }
                .buttonStyle(.icon)
                .accessibilityLabel("Close, your draft is saved")
            Spacer()
            Button("Save") { showingShare = true }
                .buttonStyle(QuietTextStyle(color: .ink))
        }
        .padding(.horizontal, 8)
        .background(Color.paper)
    }

    // MARK: + button and its fan of blocks

    private var plusButton: some View {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .light))
            .foregroundStyle(Color.ink)
            .frame(width: 52, height: 52)
            .background(Circle().fill(Color.secondaryPill))
            .rotationEffect(.degrees(fanOpen ? 45 : 0))
            .animation(.spring(duration: 0.25), value: fanOpen)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("compose"))
                    .onChanged { value in
                        if !fanOpen { withAnimation(.easeOut(duration: 0.18)) { fanOpen = true } }
                        let travelled = hypot(value.translation.width, value.translation.height)
                        hovered = travelled > 12 ? optionFrames.first { $0.value.contains(value.location) }?.key : nil
                    }
                    .onEnded { value in
                        let travelled = hypot(value.translation.width, value.translation.height)
                        if let kind = hovered {
                            add(kind)
                        } else if travelled < 12, fanOpenBeforeThisTouch {
                            closeFan()
                        }
                        fanOpenBeforeThisTouch = fanOpen
                        hovered = nil
                    }
            )
            .accessibilityLabel(fanOpen ? "Close" : "Add a block")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { withAnimation { fanOpen.toggle(); fanOpenBeforeThisTouch = fanOpen } }
    }

    @State private var fanOpenBeforeThisTouch = false

    private var fan: some View {
        VStack(spacing: 8) {
            ForEach(Block.Kind.allCases, id: \.self) { kind in
                Button { add(kind) } label: {
                    Text(kind.title)
                        .font(CoffeeFont.newsreader(15))
                        .foregroundStyle(hovered == kind ? Color.paper : Color.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Capsule().fill(hovered == kind ? Color.primaryPill : Color.card))
                        .shadow(color: Color.ink.opacity(0.12), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
                .background(GeometryReader { geo in
                    Color.clear.preference(key: OptionFrameKey.self, value: [kind: geo.frame(in: .named("compose"))])
                })
            }
        }
    }

    private func add(_ kind: Block.Kind) {
        let block = BoardLayout.newBlock(kind, below: post.blocks)
        post.blocks.append(block)
        selected = block.id
        closeFan()
    }

    private func closeFan() {
        withAnimation(.easeOut(duration: 0.18)) { fanOpen = false }
        fanOpenBeforeThisTouch = false
        hovered = nil
    }
}

private struct OptionFrameKey: PreferenceKey {
    static var defaultValue: [Block.Kind: CGRect] = [:]
    static func reduce(value: inout [Block.Kind: CGRect], nextValue: () -> [Block.Kind: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// The faint dot grid under the board, one dot per 16pt.
struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let dot = Path(ellipseIn: CGRect(x: 0, y: 0, width: 1.6, height: 1.6))
            var y: CGFloat = 8
            while y < size.height {
                var x: CGFloat = 8
                while x < size.width {
                    context.fill(dot.offsetBy(dx: x, dy: y), with: .color(Color.ink.opacity(0.09)))
                    x += 16
                }
                y += 16
            }
        }
        .background(Color.paper)
        .ignoresSafeArea()
    }
}

/// The board in edit mode: drag a block to move it, drag the corner dot to resize.
/// Whatever it lands on is pushed down and springs back if you move away;
/// on release everything floats up to fill gaps.
struct EditableBoard: View {
    @Binding var blocks: [Block]
    @Binding var selected: Block.ID?
    @State private var dragStart: [Block]?
    @State private var dragging: Block.ID?

    var body: some View {
        GeometryReader { geo in
            let col = geo.size.width / CGFloat(BoardLayout.columns)
            ZStack(alignment: .topLeading) {
                ForEach($blocks) { $block in
                    let isSelected = selected == block.id
                    BlockContent(block: block, editable: true, text: $block.text)
                        .frame(width: col * CGFloat(block.w) - 6, height: BoardLayout.rowHeight * CGFloat(block.h) - 6)
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 6).stroke(Color.ink.opacity(0.35), lineWidth: 1).padding(-3)
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if isSelected {
                                Button { remove(block.id) } label: {
                                    Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(Color.paper)
                                        .frame(width: 24, height: 24)
                                        .background(Circle().fill(Color.ink))
                                }
                                .buttonStyle(.plain)
                                .padding(4)
                                .accessibilityLabel("Remove")
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if isSelected {
                                Circle()
                                    .fill(Color.paper)
                                    .overlay(Circle().stroke(Color.ink, lineWidth: 2))
                                    .frame(width: 20, height: 20)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                                    .offset(x: 19, y: 19)
                                    .gesture(dragGesture(for: block.id, col: col, resizing: true))
                                    .accessibilityLabel("Drag to resize")
                            }
                        }
                        .scaleEffect(dragging == block.id ? 1.02 : 1)
                        .shadow(color: dragging == block.id ? Color.ink.opacity(0.18) : .clear, radius: 10, y: 6)
                        .zIndex(dragging == block.id ? 2 : (isSelected ? 1 : 0))
                        .offset(x: col * CGFloat(block.x), y: BoardLayout.rowHeight * CGFloat(block.y))
                        .animation(.spring(duration: 0.28), value: block.y)
                        .animation(.spring(duration: 0.28), value: block.x)
                        .onTapGesture { selected = block.id }
                        .gesture(dragGesture(for: block.id, col: col, resizing: false), including: block.kind == .text && isSelected ? .subviews : .all)
                }
            }
        }
        .frame(height: BoardLayout.rowHeight * CGFloat(BoardLayout.bottom(of: blocks) + 4))
    }

    private func dragGesture(for id: Block.ID, col: CGFloat, resizing: Bool) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if dragStart == nil {
                    dragStart = blocks
                    dragging = id
                    selected = id
                }
                guard let base = dragStart, let original = base.first(where: { $0.id == id }) else { return }
                let dc = Int((value.translation.width / col).rounded())
                let dr = Int((value.translation.height / BoardLayout.rowHeight).rounded())
                var held = original
                if resizing {
                    held.w = max(1, min(BoardLayout.columns - original.x, original.w + dc))
                    held.h = max(2, original.h + dr)
                } else {
                    held.x = max(0, min(BoardLayout.columns - original.w, original.x + dc))
                    held.y = max(0, original.y + dr)
                }
                let candidate = base.map { $0.id == id ? held : $0 }
                let next = BoardLayout.settle(candidate, holding: id)
                if next != blocks { blocks = next }
            }
            .onEnded { _ in
                dragStart = nil
                dragging = nil
                withAnimation(.spring(duration: 0.3)) { blocks = BoardLayout.compact(blocks) }
            }
    }

    private func remove(_ id: Block.ID) {
        withAnimation(.spring(duration: 0.3)) {
            blocks.removeAll { $0.id == id }
            blocks = BoardLayout.compact(blocks)
        }
        selected = nil
    }
}
