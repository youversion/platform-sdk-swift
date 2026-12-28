import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

struct BibleReaderNotesDrawer: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let draft: BibleReaderNoteDraft
    @State private var noteToDelete: YouVersionNote?
    @State private var showingDeleteConfirmation = false
    @State private var composerHeight: CGFloat = 240
#if !os(tvOS)
    @State private var contextProvider = ReaderAuthenticationContextProvider()
#endif

    var body: some View {
        currentView
            .modifier(NoteViewEntrance(viewKey: draft.viewKey))
            .id(draft.viewKey)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(viewModel.readerCanvasPrimaryColor)
            .foregroundStyle(viewModel.readerTextPrimaryColor)
            .presentationDetents(isComposerAlone ? [.height(composerHeight), .large] : [.large])
            .modifier(BibleReaderNoteDismissalModifier(draft: draft))
            .modifier(NoteConfirmations(draft: draft))
            .alert(NoteStrings.deleteTitle, isPresented: $showingDeleteConfirmation, presenting: noteToDelete) { note in
                Button(NoteStrings.delete, role: .destructive) {
                    Task { _ = await draft.delete(note, authorize: authorize) }
                    noteToDelete = nil
                }
                Button(String.localized("cancel"), role: .cancel) { noteToDelete = nil }
            } message: { _ in
                Text(NoteStrings.deletePermanentMessage)
            }
            .onChange(of: noteToDelete.map(draft.isDeletable)) { _, isDeletable in
                if isDeletable == false {
                    noteToDelete = nil
                    showingDeleteConfirmation = false
                }
            }
            .onChange(of: viewModel.noteIndicators.loadRevision) {
                viewModel.syncNoteDraftWithIndicators()
            }
            .onChange(of: viewModel.noteIndicators.isLoading) { _, isLoading in
                if isLoading {
                    viewModel.syncNoteDraftWithIndicators()
                }
            }
            .onChange(of: viewModel.isNotesSheetStranded) { _, isStranded in
                if isStranded {
                    viewModel.syncNoteDraftWithIndicators()
                }
            }
    }

    private var isComposerAlone: Bool {
        draft.view == .composer && draft.savedNotes.isEmpty
    }

    @ViewBuilder private var currentView: some View {
        switch draft.view {
        case .composer:
            notesList {
                noteFields
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { composerHeight = $0 }
                    .modifier(NoteListRow(insets: EdgeInsets()))
            }
        case .savedNotes:
            VStack(spacing: 0) {
                SavedNotesHeader(draft: draft)
                notesList {
                    if draft.showsSavedNotesProgress {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel(String.localized("loading"))
                            .modifier(NoteListRow())
                    } else if draft.showsSavedNotesError {
                        Text(String.localized("generic.requestErrorBody"))
                            .foregroundStyle(.red)
                            .modifier(NoteListRow())
                    }
                }
            }
        case .edit:
            ScrollView {
                noteFields
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var noteFields: some View {
        NoteFields(draft: draft, viewKey: draft.viewKey, onSave: save)
    }

    @ViewBuilder private var savedNoteRows: some View {
        VStack(spacing: 8) {
            if draft.view == .composer {
                Divider().padding(.vertical, 16)
            }
            Text(NoteStrings.previouslySaved)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .modifier(NoteListRow(insets: EdgeInsets(top: 0, leading: 24, bottom: 8, trailing: 24)))
        ForEach(draft.savedNotes) { note in
            SavedNoteCard(note: note)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .modifier(SavedNoteActions(isAvailable: viewModel.hasSavedNoteActions, isEnabled: !draft.isBusy) {
                    draft.openSavedNote(note)
                } onDelete: {
                    noteToDelete = note
                    showingDeleteConfirmation = true
                })
                .allowsHitTesting(!draft.isBusy)
                .labelStyle(.titleAndIcon)
                .disabled(draft.isBusy)
                .modifier(NoteListRow())
                .id(note.id)
        }
    }

    private func notesList(@ViewBuilder leadingRows: @escaping () -> some View) -> some View {
        ScrollViewReader { scrollProxy in
            List {
                leadingRows()
                if draft.showsSavedNotes && !draft.savedNotes.isEmpty {
                    savedNoteRows
                }
            }
            .listStyle(.plain)
#if !os(tvOS)
            .scrollContentBackground(.hidden)
#endif
            .contentMargins(.vertical, 0, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize)
            .onAppear { scrollToLastEditedNote(with: scrollProxy) }
        }
    }

    /// Brings the card the reader just edited back into view, if it is still listed.
    /// Centered, because long notes above it grow once they measure themselves and would push it past the edge.
    private func scrollToLastEditedNote(with scrollProxy: ScrollViewProxy) {
        if let noteID = draft.lastEditedNoteID, draft.savedNotes.contains(where: { $0.id == noteID }) {
            scrollProxy.scrollTo(noteID, anchor: .center)
        }
        draft.lastEditedNoteID = nil
    }

    private func save() async {
        if await draft.save(authorize: authorize) {
            viewModel.finishNote(draft)
        }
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
}

/// Fades a newly shown view in, with a slight rise into the Edit view.
/// The view the sheet opened with, and every view under Reduce Motion, is shown at once.
private struct NoteViewEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewKey: NoteViewKey
    @State private var hasAppeared = false

    func body(content: Content) -> some View {
        let isShown = reduceMotion || hasAppeared || viewKey.editingCount == 0
        let rise: CGFloat = viewKey.view == .edit ? 8 : 0
        content
            .animation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                $0.opacity(isShown ? 1 : 0).offset(y: isShown ? 0 : rise)
            }
            .onAppear { hasAppeared = true }
    }
}

private struct NoteListRow: ViewModifier {
    @Environment(BibleReaderViewModel.self) private var viewModel
    var insets = EdgeInsets(top: 0, leading: 24, bottom: 12, trailing: 24)

    func body(content: Content) -> some View {
        content
            .listRowInsets(insets)
#if !os(tvOS)
            .listRowSeparator(.hidden)
#endif
            .listRowBackground(viewModel.readerCanvasPrimaryColor)
    }
}

/// Asks before unsaved changes are lost, and reports a failed save or deletion.
private struct NoteConfirmations: ViewModifier {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Bindable var draft: BibleReaderNoteDraft

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                NoteStrings.replaceTitle, isPresented: $draft.showingReplaceConfirmation,
                titleVisibility: .visible, presenting: draft.pendingReplacementNoteID
            ) { noteID in
                Button(NoteStrings.replace, role: .destructive) { draft.confirmReplace(noteID: noteID) }
                Button(String.localized("cancel"), role: .cancel) { draft.cancelReplace() }
            } message: { _ in
                Text(NoteStrings.replaceMessage)
            }
            .alert(
                NoteStrings.discardTitle, isPresented: $draft.showingDiscardConfirmation, presenting: draft.pendingDiscardDismissal
            ) { dismissal in
                Button(NoteStrings.discard, role: .destructive) { viewModel.confirmDiscardNote(dismissal) }
                Button(String.localized("cancel"), role: .cancel) { }
            } message: { _ in
                Text(NoteStrings.discardMessage)
            }
            .alert(String.localized("error"), isPresented: $draft.showingSaveError) {
                Button(String.localized("ok"), role: .cancel) { }
            } message: {
                Text(String.localized("generic.requestErrorBody"))
            }
    }
}

/// The fields of a new note or an edited one, with Cancel and Save.
private struct NoteFields: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let draft: BibleReaderNoteDraft
    let viewKey: NoteViewKey
    let onSave: () async -> Void
    @FocusState private var isFocused: Bool

    /// Ignores text a closing field reports late, which would otherwise land in the view that replaced it.
    private var content: Binding<String> {
        Binding {
            draft.content
        } set: { newContent in
            if draft.viewKey == viewKey {
                draft.content = newContent
            }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            NoteHeader(draft: draft)
            TextField(NoteStrings.placeholder, text: content, axis: .vertical)
                .lineLimit(viewKey.view == .edit ? 1...6 : 1...3)
                .font(.body)
                .padding(12)
                .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 8))
                .focused($isFocused)
                .accessibilityIdentifier("notes.content")
                .disabled(draft.isBusy)
            ScrollView(.horizontal, showsIndicators: false) {
                let selectedRGB = draft.colorHex.flatMap(Color.rgbValue(fromHex:))
                BibleReaderHighlightColors(
                    selectedHexes: draft.colorHex.map { [$0] } ?? [],
                    availableHexes: BibleReaderHighlightColors.palette.filter { Color.rgbValue(fromHex: $0) != selectedRGB },
                    onRemove: { _ in draft.colorHex = nil },
                    onAdd: { draft.selectColor(hex: $0) },
                    hasBackground: false
                )
            }
            .frame(height: 55)
            .disabled(draft.isBusy)
            cancelAndSaveButtons
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .buttonStyle(.borderless)
        .labelStyle(.titleAndIcon)
        .onAppear {
            if viewKey.view == .edit {
                isFocused = true
            }
        }
    }

    private var cancelAndSaveButtons: some View {
        HStack {
            Button(String.localized("cancel")) {
                if viewKey.view == .edit {
                    viewModel.requestLeaveNoteEdit()
                } else {
                    viewModel.requestDismissNote()
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .disabled(draft.isBusy)
            .accessibilityIdentifier("notes.cancel")
            Spacer()
            Button {
                Task { await onSave() }
            } label: {
                HStack {
                    if draft.isSaving { ProgressView().tint(viewModel.readerCanvasPrimaryColor) }
                    Text(NoteStrings.save)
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
}

private struct SavedNotesHeader: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let draft: BibleReaderNoteDraft

    var body: some View {
        HStack(spacing: 8) {
            Image(decorative: "bookmark", bundle: .YouVersionUIBundle)
            Text(draft.referenceTitle)
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button {
                viewModel.requestDismissNote()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String.localized("close"))
            .accessibilityIdentifier("notes.close")
            .disabled(draft.isBusy)
        }
        .padding(.leading, 24)
        .padding(.trailing, 12)
        .padding(.top, 24)
        .padding(.bottom, 8)
    }
}

private struct NoteHeader: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let draft: BibleReaderNoteDraft

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            HStack(alignment: .top) {
                Image(decorative: "bookmark", bundle: .YouVersionUIBundle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.view == .edit ? NoteStrings.edit : NoteStrings.save)
                        .font(.subheadline.bold())
                        .accessibilityAddTraits(.isHeader)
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
                    Text(draft.isPublic ? NoteStrings.publicVisibility : NoteStrings.privateVisibility)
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
                SavedNoteText(text: note.content, cardTitle: titleText)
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

    private var titleText: String {
        String(format: NoteStrings.addedNote, referenceTitle)
    }

    private var title: some View {
        Text(titleText)
            .font(.subheadline)
            .multilineTextAlignment(.leading)
    }

    private var visibility: some View {
        Label(
            note.status == .public ? NoteStrings.publicVisibility : NoteStrings.privateVisibility,
            systemImage: note.status == .public ? "eye" : "eye.slash"
        )
            .font(.caption)
            .fixedSize()
    }
}

struct SavedNoteText: View {
    private static let collapsedLineLimit = 6

    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    let cardTitle: String
    @State private var isExpanded = false
    @State private var showsFullText = false
    @State private var measurements = Measurements()
    @State private var presentation = Presentation()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            noteText(lineLimit: showsFullText ? nil : Self.collapsedLineLimit)
                .modifier(RevealedHeight(height: presentation.revealedHeight))
                .background(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        noteText(lineLimit: Self.collapsedLineLimit)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                                measurements.collapsedSize = $0
                                updatePresentation()
                            }
                        noteText(lineLimit: nil)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                                measurements.fullSize = $0
                                updatePresentation()
                            }
                    }
                    .hidden()
                }
            if presentation.isTruncated {
                let label = isExpanded ? String.localized("showLess") : String.localized("showMore")
                Button(label, action: toggleExpansion)
                    .buttonStyle(.plain)
                    .font(.footnote.bold())
                    .contentShape(Rectangle().inset(by: -14))
                    .accessibilityHint(cardTitle)
            }
        }
        .padding(12)
        .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 8))
    }

    private func noteText(lineLimit: Int?) -> some View {
        Text(text)
            .font(.body)
            .lineLimit(lineLimit)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func toggleExpansion() {
        let animation: Animation? = reduceMotion ? nil : .smooth(duration: 0.3)
        if isExpanded {
            withAnimation(animation) {
                isExpanded = false
                updatePresentation()
            } completion: {
                if !isExpanded {
                    showsFullText = false
                }
            }
        } else {
            showsFullText = true
            withAnimation(animation) {
                isExpanded = true
                updatePresentation()
            }
        }
    }

    private func updatePresentation() {
        guard let updated = measurements.presentation(isExpanded: isExpanded), updated != presentation else {
            return
        }
        presentation = updated
    }
}

private struct Presentation: Equatable {
    var isTruncated = false
    var revealedHeight: CGFloat = 0
}

private final class Measurements {
    var collapsedSize: CGSize?
    var fullSize: CGSize?

    func presentation(isExpanded: Bool) -> Presentation? {
        guard let collapsedSize, let fullSize, abs(collapsedSize.width - fullSize.width) < 0.5 else {
            return nil
        }
        return Presentation(
            isTruncated: fullSize.height > collapsedSize.height + 1,
            revealedHeight: isExpanded ? fullSize.height : collapsedSize.height
        )
    }
}

private struct RevealedHeight: ViewModifier, Animatable {
    var height: CGFloat

    nonisolated var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func body(content: Content) -> some View {
        content
            .frame(height: height > 0 ? height : nil, alignment: .top)
            .clipped()
    }
}

/// Opens a saved note when tapped and deletes it when swiped. Without these a reader can still read and expand it.
private struct SavedNoteActions: ViewModifier {
    let isAvailable: Bool
    let isEnabled: Bool
    let onOpen: () -> Void
    let onDelete: () -> Void

    func body(content: Content) -> some View {
        if isAvailable {
            content
                .modifier(BibleReaderNoteTapModifier(action: onOpen))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onOpen)
#if !os(tvOS)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    deleteButton
                }
#endif
        } else {
            content
        }
    }

    private var deleteButton: some View {
        Button(action: onDelete) {
            Label(NoteStrings.delete, systemImage: "trash")
        }
        .tint(.red)
        .disabled(!isEnabled)
    }
}
