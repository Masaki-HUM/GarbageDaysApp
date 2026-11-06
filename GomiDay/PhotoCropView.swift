import SwiftUI

/// A photo waiting to be cropped into an icon.
struct CropSource: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Drag to move and pinch (or use the slider) to zoom; the circle is the icon.
struct PhotoCropView: View {
    let image: UIImage
    let onDone: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero

    private let side: CGFloat = 280
    private let maxZoom: CGFloat = 5

    /// Scale at zoom 1: the photo just covers the circle.
    private var baseScale: CGFloat {
        side / min(image.size.width, image.size.height)
    }

    var body: some View {
        let liveZoom = clamp(zoom * pinch)
        let liveOffset = clamped(CGSize(width: offset.width + drag.width, height: offset.height + drag.height), zoom: liveZoom)

        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text("位置を調整")
                    .font(.maru(22, .bold))
                Text("ドラッグで移動、ピンチで拡大できます")
                    .font(.maru(14))
                    .foregroundStyle(Palette.sub)
            }
            .padding(.top, 28)

            Spacer(minLength: 0)

            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: image.size.width * baseScale * liveZoom,
                           height: image.size.height * baseScale * liveZoom)
                    .offset(liveOffset)
                CircleHole(diameter: side)
                    .fill(Palette.ground.opacity(0.85), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                Circle()
                    .strokeBorder(Palette.mint, lineWidth: 3)
                    .frame(width: side, height: side)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity)
            .frame(height: side + 60)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onEnded { value in
                        offset = clamped(CGSize(width: offset.width + value.translation.width,
                                                height: offset.height + value.translation.height), zoom: zoom)
                    }
                    .simultaneously(with:
                        MagnifyGesture()
                            .updating($pinch) { value, state, _ in state = value.magnification }
                            .onEnded { value in
                                zoom = clamp(zoom * value.magnification)
                                offset = clamped(offset, zoom: zoom)
                            }
                    )
            )
            .accessibilityHidden(true)

            HStack(spacing: 12) {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $zoom, in: 1...maxZoom)
                    .tint(Palette.mint)
                    .accessibilityLabel("拡大")
                Image(systemName: "plus.magnifyingglass")
            }
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.sub)
            .padding(.horizontal, 32)
            .onChange(of: zoom) { offset = clamped(offset, zoom: zoom) }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Text("キャンセル")
                        .font(.maru(18, .bold))
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Palette.well, in: Capsule())
                }
                .buttonStyle(SoftPress())
                Button {
                    onDone(KindPhotos.cropped(image, to: cropRect))
                    dismiss()
                } label: {
                    PrimaryButtonLabel(title: "決定", height: 56, fontSize: 20)
                }
                .buttonStyle(SoftPress())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }

    /// The part of the photo inside the circle, in the photo's own points.
    private var cropRect: CGRect {
        let scale = baseScale * zoom
        return CGRect(x: (image.size.width * scale / 2 - side / 2 - offset.width) / scale,
                      y: (image.size.height * scale / 2 - side / 2 - offset.height) / scale,
                      width: side / scale,
                      height: side / scale)
    }

    private func clamp(_ value: CGFloat) -> CGFloat {
        min(max(value, 1), maxZoom)
    }

    /// Keeps the photo covering the whole circle.
    private func clamped(_ offset: CGSize, zoom: CGFloat) -> CGSize {
        let maxX = (image.size.width * baseScale * zoom - side) / 2
        let maxY = (image.size.height * baseScale * zoom - side) / 2
        return CGSize(width: min(max(offset.width, -maxX), maxX),
                      height: min(max(offset.height, -maxY), maxY))
    }
}

/// The whole rect with a round hole in the middle (fill with even-odd).
private struct CircleHole: Shape {
    let diameter: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addEllipse(in: CGRect(x: rect.midX - diameter / 2, y: rect.midY - diameter / 2,
                                   width: diameter, height: diameter))
        return path
    }
}
