import SwiftUI
#if os(iOS) || os(macOS) || os(visionOS)
import PhotosUI
#endif

/// Opens the system photo picker, which needs no permission.
struct ImagePickerButton: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let uploads: ProjectConfig.Uploads
    @Binding var images: [DraftImage]

    #if os(iOS) || os(macOS) || os(visionOS)
    @State private var selection: [PhotosPickerItem] = []
    @State private var isPreparing = false
    @State private var hasFailed = false

    private var remaining: Int {
        max((uploads.maxPerMessage ?? 5) - images.count, 0)
    }

    var body: some View {
        let color = remaining == 0 ? theme.textSecondary : theme.accent
        PhotosPicker(selection: $selection, maxSelectionCount: max(remaining, 1), matching: .images) {
            [color, isPreparing] in
            PickerLabel(color: color, isPreparing: isPreparing)
        }
        .buttonStyle(.plain)
        .disabled(remaining == 0 || isPreparing)
        .accessibilityLabel(strings.addImages)
        .onChange(of: selection) { items in
            guard !items.isEmpty else { return }
            selection = []
            Task { await add(items) }
        }
        .alert(strings.imageError, isPresented: $hasFailed) {
            Button(strings.dismiss, role: .cancel) { }
        }
    }

    private func add(_ items: [PhotosPickerItem]) async {
        isPreparing = true
        defer { isPreparing = false }
        for item in items.prefix(remaining) {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadUnknown)
                }
                images.append(try await DraftImage.make(from: data, uploads: uploads))
            } catch {
                hasFailed = true
            }
        }
    }
    #else
    var body: some View { EmptyView() }
    #endif
}

#if os(iOS) || os(macOS) || os(visionOS)
private struct PickerLabel: View {
    let color: Color
    let isPreparing: Bool

    /// `PhotosPicker` builds its label outside the main actor.
    nonisolated init(color: Color, isPreparing: Bool) {
        self.color = color
        self.isPreparing = isPreparing
    }

    var body: some View {
        Group {
            if isPreparing {
                ProgressView().tint(color)
            } else {
                Image(systemName: "photo.badge.plus").scaledFont(20).foregroundColor(color)
            }
        }
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }
}
#endif

/// Picked images with a button to remove each
struct DraftImagesView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    @Binding var images: [DraftImage]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(images) { image in
                    Image(decorative: image.preview, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .accessibilityElement()
                        .accessibilityLabel(strings.image)
                        .overlay(alignment: .topTrailing) {
                            Button {
                                images.removeAll { $0.id == image.id }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .black.opacity(0.7))
                                    .frame(width: 36, height: 36, alignment: .topTrailing)
                                    .padding(4)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(strings.removeImage)
                        }
                }
            }
        }
        .frame(height: 72)
    }
}

/// An image in a bubble or request, either uploaded or still on the device
enum DisplayImage: Identifiable {
    case remote(Attachment)
    case local(DraftImage)

    var id: String {
        switch self {
        case .remote(let attachment): return attachment.id
        case .local(let draft): return draft.attachmentId ?? draft.id.uuidString
        }
    }

    /// The image, if it is in memory
    @MainActor
    var thumbnail: CGImage? {
        switch self {
        case .remote(let attachment): return RemoteImageStore.shared.thumbnail(for: attachment.id)
        case .local(let draft): return draft.preview
        }
    }

    /// Width divided by height, limited so that extreme formats stay usable. Square until known.
    @MainActor
    var aspectRatio: CGFloat {
        var size = thumbnail.map { ($0.width, $0.height) }
        if case .remote(let attachment) = self, let width = attachment.width, let height = attachment.height {
            size = (width, height)
        }
        guard let (width, height) = size, width > 0, height > 0 else { return 1 }
        return min(max(CGFloat(width) / CGFloat(height), 0.6), 1.8)
    }
}

/// One image in its format, several as a grid of squares. A tap opens the full-screen preview.
struct ImageGridView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let images: [DisplayImage]

    @State private var preview: DisplayImage?
    @State private var loadedRatio: CGFloat?

    var body: some View {
        Group {
            if images.count == 1, let image = images.first {
                button(image).aspectRatio(loadedRatio ?? image.aspectRatio, contentMode: .fit)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible())], spacing: 4) {
                    ForEach(images) { button($0).aspectRatio(1, contentMode: .fit) }
                }
            }
        }
        .frame(maxWidth: 240)
        #if os(macOS)
        .sheet(item: $preview) { image in
            ImagePreviewView(strings: strings, images: images, selectedId: image.id)
                .frame(minWidth: 640, minHeight: 480)
        }
        #else
        .fullScreenCover(item: $preview) { image in
            ImagePreviewView(strings: strings, images: images, selectedId: image.id)
        }
        #endif
    }

    private func button(_ image: DisplayImage) -> some View {
        Button { preview = image } label: {
            // The clear color takes the size; the image fills it without changing the layout.
            Color.clear
                .overlay { ThumbnailView(theme: theme, image: image) { loadedRatio = image.aspectRatio } }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(strings.image)
    }
}

private struct ThumbnailView: View {
    let theme: FeaturamaTheme
    let image: DisplayImage
    let onLoad: () -> Void

    @State private var loaded: CGImage?
    @State private var hasFailed = false

    private var visible: CGImage? { loaded ?? image.thumbnail }

    var body: some View {
        ZStack {
            theme.secondary
            if let visible {
                Image(decorative: visible, scale: 1).resizable().scaledToFill()
            } else if hasFailed {
                Image(systemName: "photo").foregroundColor(theme.textSecondary)
            } else {
                ProgressView().tint(theme.accent)
            }
        }
        // A renewed URL also repeats a failed download.
        .task(id: remoteURL) {
            guard visible == nil, case .remote(let attachment) = image else { return }
            hasFailed = false
            loaded = await RemoteImageStore.shared.loadThumbnail(attachment)
            hasFailed = loaded == nil && !Task.isCancelled
            if loaded != nil { onLoad() }
        }
    }

    private var remoteURL: URL? {
        if case .remote(let attachment) = image { return attachment.url }
        return nil
    }
}

/// Full-screen preview with zoom, and paging between the images of one message
struct ImagePreviewView: View {
    let strings: FeaturamaStrings
    let images: [DisplayImage]
    @State var selectedId: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            #if os(macOS)
            if let image = images.first(where: { $0.id == selectedId }) {
                FullImageView(strings: strings, image: image)
            }
            #else
            TabView(selection: $selectedId) {
                ForEach(images) { FullImageView(strings: strings, image: $0).tag($0.id) }
            }
            .tabViewStyle(.page(indexDisplayMode: images.count > 1 ? .automatic : .never))
            .ignoresSafeArea()
            #endif

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.black.opacity(0.5)))
            }
            .buttonStyle(.plain)
            .padding(12)
            .accessibilityLabel(strings.dismiss)
        }
        .environment(\.colorScheme, .dark)
    }
}

private struct FullImageView: View {
    let strings: FeaturamaStrings
    let image: DisplayImage

    @State private var loaded: CGImage?
    @State private var hasFailed = false
    @State private var attempt = 0

    var body: some View {
        ZStack {
            if let loaded {
                #if os(iOS) || os(visionOS)
                ZoomableImage(image: loaded).ignoresSafeArea()
                #else
                Image(decorative: loaded, scale: 1).resizable().scaledToFit()
                #endif
            } else if hasFailed {
                Button(strings.retry) { attempt += 1 }.foregroundColor(.white)
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: hasFailed ? .contain : .ignore)
        .accessibilityLabel(strings.image)
        .task(id: attempt) {
            hasFailed = false
            switch image {
            case .remote(let attachment):
                loaded = await RemoteImageStore.shared.load(attachment, maxPixelSize: PreparedImage.maxPixelSize)
            case .local(let draft):
                loaded = await PreparedImage.decode(draft.image.data, maxPixelSize: PreparedImage.maxPixelSize)
            }
            hasFailed = loaded == nil && !Task.isCancelled
        }
    }
}

#if os(iOS) || os(visionOS)
/// Pinch and double-tap zoom, as in Photos
private struct ZoomableImage: UIViewRepresentable {
    let image: CGImage

    func makeUIView(context: Context) -> ZoomView { ZoomView(image: UIImage(cgImage: image)) }
    func updateUIView(_ view: ZoomView, context: Context) { }

    final class ZoomView: UIScrollView, UIScrollViewDelegate {
        private let imageView: UIImageView

        init(image: UIImage) {
            imageView = UIImageView(image: image)
            super.init(frame: .zero)
            delegate = self
            maximumZoomScale = 4
            showsVerticalScrollIndicator = false
            showsHorizontalScrollIndicator = false
            contentInsetAdjustmentBehavior = .never
            imageView.contentMode = .scaleAspectFit
            addSubview(imageView)
            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom))
            doubleTap.numberOfTapsRequired = 2
            addGestureRecognizer(doubleTap)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not available") }

        override func layoutSubviews() {
            super.layoutSubviews()
            // Only while not zoomed: the scroll view moves the image itself otherwise.
            if zoomScale == 1, imageView.frame.size != bounds.size {
                imageView.frame = CGRect(origin: .zero, size: bounds.size)
                contentSize = bounds.size
            }
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        @objc private func toggleZoom(_ gesture: UITapGestureRecognizer) {
            guard zoomScale == 1 else { return setZoomScale(1, animated: true) }
            let point = gesture.location(in: imageView)
            zoom(to: CGRect(
                x: point.x - bounds.width / 5, y: point.y - bounds.height / 5,
                width: bounds.width / 2.5, height: bounds.height / 2.5
            ), animated: true)
        }
    }
}
#endif
