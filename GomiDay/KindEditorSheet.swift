import SwiftUI
import PhotosUI

/// Which kind the editor sheet is open for.
enum KindSheet: Identifiable {
    case new
    case edit(GarbageKind)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let kind): kind.id
        }
    }

    var kind: GarbageKind? {
        if case .edit(let kind) = self { kind } else { nil }
    }
}

/// Add a garbage kind, or rename / recolor / change the icon / delete one.
struct KindEditorSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GarbageKind
    @State private var confirmingDelete = false
    /// The photo shown while editing; saved to disk only on 保存.
    @State private var photo: UIImage?
    /// The whole photo `photo` was cropped from, for 位置を調整.
    @State private var originalPhoto: UIImage?
    @State private var cropSource: CropSource?
    @State private var usesPhoto: Bool
    @State private var photoChanged = false
    @State private var pickerItem: PhotosPickerItem?
    @FocusState private var nameFocused: Bool
    private let isEditing: Bool
    private let onSave: (GarbageKind) -> Void

    init(editing: GarbageKind?, onSave: @escaping (GarbageKind) -> Void = { _ in }) {
        isEditing = editing != nil
        _draft = State(initialValue: editing ?? GarbageKind(id: UUID().uuidString, name: "", mark: .plain, color: .mint))
        _photo = State(initialValue: editing.flatMap(KindPhotos.image(for:)))
        _originalPhoto = State(initialValue: editing.flatMap(KindPhotos.original(for:)))
        _usesPhoto = State(initialValue: editing?.photoVersion != nil)
        self.onSave = onSave
    }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(spacing: 12) {
                    Text(isEditing ? "ごみの種類を編集" : "ごみの種類を追加")
                        .font(.maru(22, .bold))
                    GarbageIcon(mark: draft.mark, color: draft.color, photo: usesPhoto ? photo : nil, size: 96)
                    if usesPhoto, let photo {
                        Button { cropSource = CropSource(image: originalPhoto ?? photo) } label: {
                            Label("位置を調整", systemImage: "crop")
                                .font(.maru(14, .bold))
                                .foregroundStyle(Palette.ink)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(Palette.well, in: Capsule())
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(SoftPress())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 28)

                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle("名前")
                    TextField("例：ペットボトル", text: $draft.name)
                        .font(.maru(18, .bold))
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(Palette.well, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .onChange(of: draft.name) { _, name in
                            if name.count > GarbageKind.nameLimit {
                                draft.name = String(name.prefix(GarbageKind.nameLimit))
                            }
                        }
                }
                .panel()

                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle("色")
                    HStack {
                        ForEach(KindColor.allCases) { color in
                            colorButton(color)
                            if color != KindColor.allCases.last { Spacer(minLength: 0) }
                        }
                    }
                    sectionTitle("アイコン").padding(.top, 14)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            VStack(spacing: 2) {
                                if let photo {
                                    GarbageIcon(mark: draft.mark, color: draft.color, photo: photo, size: 44)
                                } else {
                                    Image(systemName: "photo")
                                        .font(.system(size: 18, weight: .semibold))
                                        .frame(width: 44, height: 44)
                                        .background(Palette.well, in: Circle())
                                }
                                Text("写真").font(.maru(12, .bold)).lineLimit(1)
                            }
                            .choiceTile(isOn: usesPhoto)
                        }
                        .buttonStyle(SoftPress())
                        .accessibilityLabel("写真から選ぶ")
                        .accessibilityAddTraits(usesPhoto ? .isSelected : [])

                        ForEach(KindMark.allCases) { mark in
                            ChoiceTile(isOn: !usesPhoto && draft.mark == mark) {
                                draft.mark = mark
                                usesPhoto = false
                            } content: {
                                GarbageIcon(mark: mark, color: draft.color, size: 44)
                                Text(mark.name).font(.maru(12, .bold)).lineLimit(1)
                            }
                            .accessibilityLabel("マーク \(mark.name)")
                        }
                    }
                }
                .panel()

                if isEditing { deleteArea }
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                draft.name = trimmedName
                applyPhoto()
                store.upsertKind(draft)
                onSave(draft)
                dismiss()
            } label: {
                PrimaryButtonLabel(title: isEditing ? "保存する" : "追加する")
                    .opacity(trimmedName.isEmpty ? 0.4 : 1)
            }
            .buttonStyle(SoftPress())
            .disabled(trimmedName.isEmpty)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(Palette.ground.ignoresSafeArea(edges: .bottom))
        }
        .animation(.snappy, value: draft)
        .animation(.snappy, value: usesPhoto)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = KindPhotos.downscaled(from: data) {
                    cropSource = CropSource(image: image)
                }
                pickerItem = nil
            }
        }
        .fullScreenCover(item: $cropSource) { source in
            PhotoCropView(image: source.image) { cropped in
                photo = cropped
                originalPhoto = source.image
                usesPhoto = true
                photoChanged = true
            }
        }
        .onAppear {
            if !isEditing { nameFocused = true }
            #if DEBUG
            if UserDefaults.standard.string(forKey: "screen") == "crop", let source = originalPhoto ?? photo {
                cropSource = CropSource(image: source)
            }
            #endif
        }
        .confirmationDialog("「\(draft.name)」を削除しますか？", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("削除する", role: .destructive) {
                store.deleteKind(draft.id)
                dismiss()
            }
        } message: {
            Text("この種類の「出せた！」の記録も消えます。")
        }
        .presentationDetents([.large])
        .presentationCornerRadius(32)
        .presentationBackground(Palette.ground)
    }

    /// Writes or removes the photo file to match the chosen icon.
    private func applyPhoto() {
        if usesPhoto, let photo {
            if photoChanged || draft.photoVersion == nil {
                draft.photoVersion = KindPhotos.save(photo, original: originalPhoto, for: draft.id)
            }
        } else if draft.photoVersion != nil {
            draft.photoVersion = nil
            KindPhotos.delete(for: draft.id)
        }
    }

    @ViewBuilder
    private var deleteArea: some View {
        if store.state.isInUse(draft) {
            Text("ごみの日で使っているため削除できません")
                .font(.maru(14))
                .foregroundStyle(Palette.sub)
                .frame(maxWidth: .infinity, minHeight: 44)
        } else {
            Button("この種類を削除") { confirmingDelete = true }
                .font(.maru(16, .bold))
                .foregroundStyle(Palette.sub)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.maru(16, .bold))
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func colorButton(_ color: KindColor) -> some View {
        let on = draft.color == color
        return Button { draft.color = color } label: {
            ZStack {
                Circle().fill(color.main)
                if on { LineIcon(glyph: .check, size: 20, lineWidth: 3.2) }
            }
            .frame(width: 40, height: 40)
            .background(Circle().stroke(on ? Palette.ink : .clear, lineWidth: 2).frame(width: 48, height: 48))
            .frame(width: 48, height: 48)
        }
        .buttonStyle(SoftPress())
        .accessibilityLabel(color.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
