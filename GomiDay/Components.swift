import SwiftUI

/// Small rounded label (`.ch` in the design): "あと2日", "20:00".
struct Chip<Content: View>: View {
    var background: Color
    var fontSize: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 6) { content }
            .font(.maru(fontSize, .bold))
            .foregroundStyle(Palette.ink)
            .lineLimit(1)
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
            .background(background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension Chip where Content == Text {
    init(_ text: String, background: Color, fontSize: CGFloat = 14) {
        self.init(background: background, fontSize: fontSize) { Text(text) }
    }
}

/// 44pt round button with a chevron (`.nv`).
struct CircleNavButton: View {
    let glyph: LineGlyph
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            LineIcon(glyph: glyph, size: 22, lineWidth: 2.4)
                .frame(width: 44, height: 44)
                .background(Palette.well, in: Circle())
        }
        .buttonStyle(SoftPress())
        .accessibilityLabel(label)
    }
}

/// Round colored badge holding a line icon (`.ic`).
struct IconBadge: View {
    let glyph: LineGlyph
    var background: Color
    var size: CGFloat = 48
    var iconSize: CGFloat = 24
    var lineWidth: CGFloat = 2.2

    var body: some View {
        LineIcon(glyph: glyph, size: iconSize, lineWidth: lineWidth)
            .frame(width: size, height: size)
            .background(background, in: Circle())
    }
}

/// Big coral call-to-action (`.bt`).
struct PrimaryButtonLabel: View {
    let title: String
    var showsCheck = false
    var height: CGFloat = 64
    var fontSize: CGFloat = 22

    var body: some View {
        HStack(spacing: 10) {
            if showsCheck { LineIcon(glyph: .check, size: 24, lineWidth: 3.2) }
            Text(title)
        }
        .font(.maru(fontSize, .bold))
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(Palette.coral, in: Capsule())
    }
}

/// Selectable tile with a coral check badge (ごみの種類, マーク).
struct ChoiceTile<Content: View>: View {
    let isOn: Bool
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) { content }
                .choiceTile(isOn: isOn)
        }
        .buttonStyle(SoftPress())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension View {
    /// The look of `ChoiceTile`, for tiles that are some other kind of control (e.g. a photo picker).
    func choiceTile(isOn: Bool) -> some View {
        self.foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(isOn ? Palette.mintLight : Palette.ground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isOn ? Palette.mint : Palette.tileLine, lineWidth: isOn ? 3 : 1.5)
            )
            .overlay(alignment: .topTrailing) {
                if isOn {
                    LineIcon(glyph: .check, size: 16, lineWidth: 3.4)
                        .frame(width: 24, height: 24)
                        .background(Palette.coral, in: Circle())
                        .offset(x: 4, y: -4)
                        .transition(.scale.combined(with: .opacity))
                }
            }
    }
}

/// Pill switch showing オン / オフ inside the track.
struct PillSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button {
            withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
        } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? Palette.mint : Palette.tileLine)
                Text(on ? "オン" : "オフ")
                    .font(.maru(13, .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: on ? .leading : .trailing)
                    .padding(.horizontal, 10)
                Circle().fill(.white).frame(width: 30, height: 30).padding(4)
            }
            .frame(width: 70, height: 38)
            .frame(height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// Wraps children onto new lines (the monthly record dots).
struct FlowLayout: Layout {
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(width: bounds.width, subviews: subviews).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (frames, CGSize(width: maxX, height: y + rowHeight))
    }
}

/// Bottom sheet with a wheel picker for a reminder time.
struct TimePickerSheet: View {
    let title: String
    @State var minutes: Int
    let onDone: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    private var date: Binding<Date> {
        Binding {
            DateText.calendar.date(byAdding: .minute, value: minutes, to: DateText.calendar.startOfDay(for: .now))!
        } set: { newValue in
            let c = DateText.calendar.dateComponents([.hour, .minute], from: newValue)
            minutes = c.hour! * 60 + c.minute!
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.maru(18, .bold))
                .foregroundStyle(Palette.ink)
                .padding(.top, 24)
            DatePicker(title, selection: date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "ja_JP"))
            Button {
                onDone(minutes)
                dismiss()
            } label: {
                PrimaryButtonLabel(title: "決定", height: 56, fontSize: 20)
            }
            .buttonStyle(SoftPress())
            .padding(.horizontal, 20)
        }
        .presentationDetents([.height(360)])
        .presentationCornerRadius(32)
        .presentationBackground(Palette.ground)
    }
}
