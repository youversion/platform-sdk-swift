import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

struct BibleReaderNotesDrawer: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Bindable var draft: BibleReaderNoteDraft
    @FocusState private var isEditing: Bool
    @State private var noteToDelete: YouVersionNote?
    @State private var showingDeleteConfirmation = false
    @State private var noteToEdit: YouVersionNote?
    @State private var showingReplaceConfirmation = false
    @State private var contentHeight: CGFloat = 240
#if !os(tvOS)
    @State private var contextProvider = ReaderAuthenticationContextProvider()
#endif

    var body: some View {
        List {
            VStack(spacing: 8) {
                HStack {
                    Button {
                        viewModel.requestDismissNote()
                    } label: {
                        Image(systemName: "chevron.backward")
                            .font(.title3.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(String.localized("back"))
                    .accessibilityIdentifier("notes.back")
                    .disabled(draft.isBusy)
                    Spacer()
                }
                NoteHeader(draft: draft)
                TextField(String.localized("notesPlaceholder"), text: $draft.content, axis: .vertical)
                    .lineLimit(1...3)
                    .font(.body)
                    .padding(12)
                    .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 8))
                    .focused($isEditing)
                    .accessibilityIdentifier("notes.content")
                    .disabled(draft.isBusy)
                ScrollView(.horizontal, showsIndicators: false) {
                    let selectedRGB = draft.colorHex.flatMap(Color.rgbValue(fromHex:))
                    BibleReaderHighlightColors(
                        selectedHexes: draft.colorHex.map { [$0] } ?? [],
                        availableHexes: BibleReaderHighlightColors.palette.filter { Color.rgbValue(fromHex: $0) != selectedRGB },
                        hasBackground: false,
                        onRemove: { _ in draft.colorHex = nil },
                        onAdd: { draft.selectColor(hex: $0) }
                    )
                }
                .frame(height: 55)
                .disabled(draft.isBusy)
                cancelAndSaveButtons

            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .buttonStyle(.borderless)
            .labelStyle(.titleAndIcon)
            .listRowInsets(EdgeInsets())
#if !os(tvOS)
            .listRowSeparator(.hidden)
#endif
            .listRowBackground(viewModel.readerCanvasPrimaryColor)
            if !draft.savedNotes.isEmpty {
                VStack(spacing: 8) {
                    Divider().padding(.vertical, 16)
                    Text(String.localized("notesPreviouslySaved"))
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 8, trailing: 24))
#if !os(tvOS)
                .listRowSeparator(.hidden)
#endif
                .listRowBackground(viewModel.readerCanvasPrimaryColor)
                ForEach(draft.savedNotes) { note in
                    SavedNoteCard(note: note)
                        .contentShape(Rectangle())
                        .modifier(BibleReaderNoteTapModifier { selectSavedNote(note) })
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { selectSavedNote(note) }
                        .allowsHitTesting(!draft.isBusy)
                        .labelStyle(.titleAndIcon)
                        .disabled(draft.isBusy)
                        .modifier(SavedNoteActions(isEnabled: !draft.isBusy) {
                            noteToDelete = note
                            showingDeleteConfirmation = true
                        })
                        .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 12, trailing: 24))
#if !os(tvOS)
                        .listRowSeparator(.hidden)
#endif
                        .listRowBackground(viewModel.readerCanvasPrimaryColor)
                }
            }
        }
        .listStyle(.plain)
#if !os(tvOS)
        .scrollContentBackground(.hidden)
#endif
        .background(viewModel.readerCanvasPrimaryColor)
        .contentMargins(.vertical, 0, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .presentationDetents(draft.savedNotes.isEmpty ? [.height(contentHeight), .large] : [.large])
        .modifier(BibleReaderNoteDismissalModifier(draft: draft))
        .confirmationDialog(String.localized("notesReplaceTitle"), isPresented: $showingReplaceConfirmation, titleVisibility: .visible) {
            Button(String.localized("notesReplace"), role: .destructive) {
                if let noteToEdit { edit(noteToEdit) }
                noteToEdit = nil
            }
            Button(String.localized("cancel"), role: .cancel) { noteToEdit = nil }
        } message: {
            Text(String.localized("notesReplaceMessage"))
        }
        .alert(String.localized("notesDeleteTitle"), isPresented: $showingDeleteConfirmation, presenting: noteToDelete) { note in
            Button(String.localized("notesDelete"), role: .destructive) {
                Task { _ = await draft.delete(note, authorize: authorize) }
                noteToDelete = nil
            }
            Button(String.localized("cancel"), role: .cancel) { noteToDelete = nil }
        } message: { _ in
            Text(String.localized("notesDeleteMessage"))
        }
        .alert(String.localized("notesDiscardTitle"), isPresented: $draft.showingDiscardConfirmation) {
            Button(String.localized("notesDiscard"), role: .destructive) { viewModel.discardNote() }
            Button(String.localized("cancel"), role: .cancel) { }
        } message: {
            Text(String.localized("notesDiscardMessage"))
        }
        .alert(String.localized("error"), isPresented: $draft.showingSaveError) {
            Button(String.localized("ok"), role: .cancel) { }
        } message: {
            Text(String.localized("generic.requestErrorBody"))
        }
    }

    private var cancelAndSaveButtons: some View {
        HStack {
            Button(String.localized("cancel")) { viewModel.requestDismissNote() }
                .frame(minWidth: 44, minHeight: 44)
                .disabled(draft.isBusy)
            Spacer()
            Button {
                Task {
                    if await draft.save(authorize: authorize) {
                        isEditing = false
                        viewModel.finishNote(draft)
                    }
                }
            } label: {
                HStack {
                    if draft.isSaving { ProgressView().tint(viewModel.readerCanvasPrimaryColor) }
                    Text(String.localized("notesSave"))
                }
                .font(.subheadline.bold())
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .foregroundStyle(viewModel.readerCanvasPrimaryColor)
                .background(viewModel.readerTextPrimaryColor, in: Capsule())
                .opacity(draft.canSave ? 1 : 0.5)
            }
            .buttonStyle(.plain)
            .disabled(!draft.canSave)
            .accessibilityIdentifier("notes.submit")
        }
    }

    private func selectSavedNote(_ note: YouVersionNote) {
        guard !draft.isBusy else {
            return
        }
        if draft.editingNote?.id == note.id {
            isEditing = true
        } else if draft.hasChanges {
            noteToEdit = note
            showingReplaceConfirmation = true
        } else {
            edit(note)
        }
    }

    private func edit(_ note: YouVersionNote) {
        draft.edit(noteID: note.id)
        isEditing = true
    }

    private func authorize() async throws {
        if YouVersionAPI.hasPermission(BibleReaderViewModel.notesPermission), await YouVersionAPI.hasValidToken() {
            return
        }
        guard YouVersionPlatformConfiguration.isSignInEnabled else {
            throw YouVersionAPIError.missingAuthentication
        }
        let permissions = BibleReaderViewModel.signInPermissions
#if !os(tvOS)
        let result = try await YouVersionAPI.Users.signIn(permissions: permissions, contextProvider: contextProvider)
#else
        let result = try await YouVersionAPI.Users.signIn(permissions: permissions)
#endif
        guard result.permissionValues.contains(BibleReaderViewModel.notesPermission) else {
            throw YouVersionAPIError.notPermitted
        }
    }

    // TODO: Replace fallback template with String.localized("notesAddedNoteOnPassage") once platform-localization#114 syncs.
    /// Returns the saved-note header with each `{{passage}}` token replaced by `passage`.
    nonisolated static func addedNoteTitle(
        passage: String,
        template: String = "You added a note on {{passage}}"
    ) -> String {
        template.replacingOccurrences(of: "{{passage}}", with: passage)
    }
}

private struct NoteHeader: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var draft: BibleReaderNoteDraft

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            HStack(alignment: .top) {
                Image(decorative: "bookmark", bundle: .YouVersionUIBundle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String.localized("notesSave")).font(.subheadline.bold())
                    let referenceTitle = viewModel.noteEditorReferenceTitle(for: draft)
                    if !referenceTitle.isEmpty {
                        Text(referenceTitle).font(.caption)
                    }
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 8)
            }
            Button {
                draft.isPublic.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: draft.isPublic ? "eye" : "eye.slash")
                        .accessibilityHidden(true)
                    Text(draft.isPublic ? String.localized("notesPublic") : String.localized("notesPrivate"))
                }
                .font(.caption)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(viewModel.readerCanvasPrimaryColor, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(viewModel.readerBorderPrimaryColor, lineWidth: 1)
                }
                .frame(minHeight: 44, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(draft.isBusy)
            .accessibilityIdentifier("notes.visibility")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SavedNoteCard: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(\.colorScheme) private var colorScheme
    let note: YouVersionNote

    private var referenceTitle: String {
        viewModel.noteReferenceTitle(for: note.references ?? [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top) {
                    title
                    Spacer(minLength: 8)
                    visibility
                }
                VStack(alignment: .leading, spacing: 8) {
                    title
                    visibility
                }
            }
            if !note.content.isEmpty {
                Text(note.content)
                    .font(.body)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 8))
            }
            HStack(spacing: 4) {
                Spacer(minLength: 8)
                if let color = note.color {
                    Circle()
                        .fill(Color(hex: color).highlightFill(isDarkTheme: colorScheme == .dark))
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)
                }
                if let createdTime = note.createdTime {
                    BibleReaderNoteAge(createdTime: createdTime)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(viewModel.readerCanvasPrimaryColor, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(viewModel.readerTextPrimaryColor.opacity(0.1))
        }
    }

    private var title: some View {
        Text(BibleReaderNotesDrawer.addedNoteTitle(passage: referenceTitle))
            .font(.subheadline)
            .multilineTextAlignment(.leading)
    }

    private var visibility: some View {
        Label(
            note.status == .public ? String.localized("notesPublic") : String.localized("notesPrivate"),
            systemImage: note.status == .public ? "eye" : "eye.slash"
        )
            .font(.caption)
            .fixedSize()
    }
}

private struct SavedNoteActions: ViewModifier {
    let isEnabled: Bool
    let onDelete: () -> Void

    func body(content: Content) -> some View {
#if !os(tvOS)
        content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
            deleteButton
        }
#else
        content
#endif
    }

    private var deleteButton: some View {
        Button(action: onDelete) {
            Label(String.localized("notesDelete"), systemImage: "trash")
        }
        .tint(.red)
        .disabled(!isEnabled)
    }
}
