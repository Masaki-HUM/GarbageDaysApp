import SwiftUI

// MARK: - Line icons (24×24 stroke icons from the design)

enum LineGlyph {
    case check, chevronLeft, chevronRight, bell, clock, home, calendar, sliders, star, pin, person
}

struct LineIcon: View {
    let glyph: LineGlyph
    var size: CGFloat = 24
    var lineWidth: CGFloat = 2
    var color: Color = Palette.ink
    /// Fill behind hollow knobs (the slider circles), so the line doesn't show through.
    var knockout: Color = Palette.ground

    var body: some View {
        Canvas { ctx, canvas in
            let scale = canvas.width / 24
            ctx.scaleBy(x: scale, y: scale)
            let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            for part in glyph.parts {
                if part.knockout { ctx.fill(part.path, with: .color(knockout)) }
                ctx.stroke(part.path, with: .color(color), style: style)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private func polyline(_ points: [(CGFloat, CGFloat)], closed: Bool = false) -> Path {
    var p = Path()
    p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
    if closed { p.closeSubpath() }
    return p
}

private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

private extension LineGlyph {
    var parts: [(path: Path, knockout: Bool)] {
        switch self {
        case .check:
            return [(polyline([(5, 12.5), (9.5, 17), (19, 7.5)]), false)]
        case .chevronLeft:
            return [(polyline([(15, 6), (9, 12), (15, 18)]), false)]
        case .chevronRight:
            return [(polyline([(9, 6), (15, 12), (9, 18)]), false)]
        case .bell:
            var p = Path()
            p.move(to: CGPoint(x: 6, y: 17))
            p.addLine(to: CGPoint(x: 6, y: 11))
            p.addArc(center: CGPoint(x: 12, y: 11), radius: 6, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: 18, y: 17))
            p.addLine(to: CGPoint(x: 19.5, y: 19))
            p.addLine(to: CGPoint(x: 4.5, y: 19))
            p.closeSubpath()
            return [(p, false), (polyline([(10, 21), (14, 21)]), false)]
        case .clock:
            return [(circle(12, 12, 8.5), false), (polyline([(12, 7.5), (12, 12), (15, 14)]), false)]
        case .home:
            var p = Path()
            p.addLines([CGPoint(x: 4, y: 11), CGPoint(x: 12, y: 4), CGPoint(x: 20, y: 11), CGPoint(x: 20, y: 19)])
            p.addQuadCurve(to: CGPoint(x: 19, y: 20), control: CGPoint(x: 20, y: 20))
            p.addLine(to: CGPoint(x: 5, y: 20))
            p.addQuadCurve(to: CGPoint(x: 4, y: 19), control: CGPoint(x: 4, y: 20))
            p.closeSubpath()
            return [(p, false)]
        case .calendar:
            return [
                (Path(roundedRect: CGRect(x: 4, y: 5, width: 16, height: 15), cornerRadius: 3), false),
                (polyline([(8, 3), (8, 7)]), false),
                (polyline([(16, 3), (16, 7)]), false),
                (polyline([(4, 10), (20, 10)]), false),
            ]
        case .sliders:
            return [
                (polyline([(5, 8), (19, 8)]), false),
                (polyline([(5, 16), (19, 16)]), false),
                (circle(9, 8, 2.3), true),
                (circle(15, 16, 2.3), true),
            ]
        case .star:
            return [(polyline([(12, 3), (14.7, 8.6), (20.8, 9.5), (16.4, 13.8), (17.4, 19.9),
                               (12, 17), (6.6, 19.9), (7.6, 13.8), (3.2, 9.5), (9.3, 8.6)], closed: true), false)]
        case .pin:
            var p = Path()
            p.move(to: CGPoint(x: 12, y: 21))
            p.addCurve(to: CGPoint(x: 5.5, y: 10), control1: CGPoint(x: 12, y: 21), control2: CGPoint(x: 5.5, y: 15.3))
            p.addArc(center: CGPoint(x: 12, y: 10), radius: 6.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addCurve(to: CGPoint(x: 12, y: 21), control1: CGPoint(x: 18.5, y: 15.3), control2: CGPoint(x: 12, y: 21))
            p.closeSubpath()
            return [(p, false), (circle(12, 10, 2.3), false)]
        case .person:
            var p = Path()
            p.move(to: CGPoint(x: 5, y: 20))
            p.addCurve(to: CGPoint(x: 12, y: 13), control1: CGPoint(x: 5, y: 16.1), control2: CGPoint(x: 8.1, y: 13))
            p.addCurve(to: CGPoint(x: 19, y: 20), control1: CGPoint(x: 15.9, y: 13), control2: CGPoint(x: 19, y: 16.1))
            return [(circle(12, 8, 3.5), false), (p, false)]
        }
    }
}

// MARK: - Garbage kind icons (drawn from 素材画像/icon-*.svg, 256×256)

struct GarbageIcon: View {
    let mark: KindMark
    let color: KindColor
    /// The user's own photo; replaces the drawn mark when set.
    var photo: UIImage?
    var size: CGFloat = 48

    init(mark: KindMark, color: KindColor, photo: UIImage? = nil, size: CGFloat = 48) {
        self.mark = mark
        self.color = color
        self.photo = photo
        self.size = size
    }

    init(kind: GarbageKind, size: CGFloat = 48) {
        self.init(mark: kind.mark, color: kind.color, photo: KindPhotos.image(for: kind), size: size)
    }

    var body: some View {
        Group {
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size * 216 / 256, height: size * 216 / 256)
                    .clipShape(Circle())
                    .padding(size * 8 / 256)
                    .background(color.light, in: Circle())
                    .padding(size * 12 / 256)
            } else {
                drawn
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var drawn: some View {
        Canvas { ctx, canvas in
            let s = canvas.width / 256
            ctx.scaleBy(x: s, y: s)
            ctx.fill(circle(128, 128, 116), with: .color(color.light))

            if mark == .bottles {
                drawBottles(&ctx)
                return
            }
            ctx.fill(polyline([(73, 89), (183, 89), (173, 200), (83, 200)], closed: true), with: .color(color.main))
            var lid = polyline([(65, 86), (191, 86)])
            lid.addPath(polyline([(99, 64), (157, 64)]))
            ctx.stroke(lid, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 10, lineCap: .round))

            switch mark {
            case .flame:
                var outer = Path()
                outer.move(to: CGPoint(x: 128, y: 119))
                outer.addCurve(to: CGPoint(x: 128, y: 176), control1: CGPoint(x: 106, y: 142), control2: CGPoint(x: 106, y: 165))
                outer.addCurve(to: CGPoint(x: 128, y: 119), control1: CGPoint(x: 150, y: 165), control2: CGPoint(x: 150, y: 142))
                ctx.fill(outer, with: .color(Color(hex: 0xFFF5D6)))
                var inner = Path()
                inner.move(to: CGPoint(x: 128, y: 139))
                inner.addCurve(to: CGPoint(x: 128, y: 163), control1: CGPoint(x: 120, y: 149), control2: CGPoint(x: 120, y: 158))
                inner.addCurve(to: CGPoint(x: 128, y: 139), control1: CGPoint(x: 136, y: 158), control2: CGPoint(x: 136, y: 149))
                ctx.fill(inner, with: .color(Palette.coral))
            case .cross:
                var x = polyline([(104, 115), (152, 163)])
                x.addPath(polyline([(152, 115), (104, 163)]))
                ctx.stroke(x, with: .color(.white), style: StrokeStyle(lineWidth: 11, lineCap: .round))
            case .plastic:
                ctx.fill(polyline([(105, 119), (151, 119), (143, 133), (155, 143), (128, 174), (101, 143), (113, 133)], closed: true),
                         with: .color(.white))
            case .paper:
                ctx.fill(Path(CGRect(x: 102, y: 115, width: 52, height: 51)), with: .color(Color(hex: 0xFFF8EB)))
                var lines = polyline([(112, 130), (144, 130)])
                lines.addPath(polyline([(112, 142), (144, 142)]))
                lines.addPath(polyline([(112, 154), (134, 154)]))
                ctx.stroke(lines, with: .color(color.main), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            case .recycle, .bottles, .plain:
                break
            }
        }
        .overlay {
            switch mark {
            case .recycle:
                Image(systemName: "arrow.3.trianglepath")
                    .font(.system(size: size * 0.25, weight: .heavy))
                    .foregroundStyle(Color(hex: 0x18A538))
                    .offset(y: size * 18 / 256)
            case .plastic:
                Text("PL")
                    .font(.system(size: size * 19 / 256, weight: .bold))
                    .foregroundStyle(color.main)
                    .offset(y: size * 18 / 256)
            default:
                EmptyView()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func drawBottles(_ ctx: inout GraphicsContext) {
        var left = Path()
        left.addLines([CGPoint(x: 86, y: 92), CGPoint(x: 123, y: 92), CGPoint(x: 123, y: 105), CGPoint(x: 131, y: 119), CGPoint(x: 131, y: 171)])
        left.addCurve(to: CGPoint(x: 113, y: 188), control1: CGPoint(x: 131, y: 181), control2: CGPoint(x: 123, y: 188))
        left.addLine(to: CGPoint(x: 93, y: 188))
        left.addCurve(to: CGPoint(x: 75, y: 171), control1: CGPoint(x: 83, y: 188), control2: CGPoint(x: 75, y: 181))
        left.addLines([CGPoint(x: 75, y: 171), CGPoint(x: 75, y: 119), CGPoint(x: 86, y: 105)])
        left.closeSubpath()
        ctx.fill(left, with: .color(color.main))

        var right = Path()
        right.addLines([CGPoint(x: 142, y: 76), CGPoint(x: 172, y: 76), CGPoint(x: 172, y: 98), CGPoint(x: 180, y: 113), CGPoint(x: 180, y: 171)])
        right.addCurve(to: CGPoint(x: 163, y: 188), control1: CGPoint(x: 180, y: 181), control2: CGPoint(x: 173, y: 188))
        right.addLine(to: CGPoint(x: 150, y: 188))
        right.addCurve(to: CGPoint(x: 133, y: 171), control1: CGPoint(x: 140, y: 188), control2: CGPoint(x: 133, y: 181))
        right.addLines([CGPoint(x: 133, y: 171), CGPoint(x: 133, y: 113), CGPoint(x: 142, y: 98)])
        right.closeSubpath()
        ctx.fill(right, with: .color(color == .mint ? Palette.lavender : Palette.mint))

        var labels = polyline([(86, 122), (120, 122)])
        labels.addPath(polyline([(142, 117), (176, 117)]))
        ctx.stroke(labels, with: .color(.white), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        var caps = polyline([(98, 89), (111, 89)])
        caps.addPath(polyline([(151, 75), (163, 75)]))
        ctx.stroke(caps, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 8, lineCap: .round))
    }
}

// MARK: - Smiling bin (素材画像/app-icon-gomiday.svg, empty-state-all-done.svg)

struct SmileBin: View {
    var size: CGFloat = 120
    var showsCheck = true

    var body: some View {
        Canvas { ctx, canvas in
            // Crop the 1024 icon artwork to the bin + check.
            let s = canvas.width / 680
            ctx.scaleBy(x: s, y: s)
            ctx.translateBy(x: -230, y: -180)
            ctx.fill(polyline([(314, 372), (710, 372), (674, 775), (350, 775)], closed: true), with: .color(Palette.mint))
            var lid = polyline([(282, 366), (742, 366)])
            var handle = Path()
            handle.move(to: CGPoint(x: 416, y: 287))
            handle.addQuadCurve(to: CGPoint(x: 608, y: 287), control: CGPoint(x: 512, y: 214))
            lid.addPath(handle)
            ctx.stroke(lid, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 38, lineCap: .round))
            ctx.fill(circle(446, 535, 25), with: .color(Palette.ink))
            ctx.fill(circle(578, 535, 25), with: .color(Palette.ink))
            var smile = Path()
            smile.move(to: CGPoint(x: 449, y: 629))
            smile.addQuadCurve(to: CGPoint(x: 575, y: 629), control: CGPoint(x: 512, y: 681))
            ctx.stroke(smile, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 31, lineCap: .round))
            if showsCheck {
                ctx.stroke(polyline([(714, 694), (766, 745), (865, 612)]), with: .color(Palette.coral),
                           style: StrokeStyle(lineWidth: 42, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
