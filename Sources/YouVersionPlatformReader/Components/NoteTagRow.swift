import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

struct NoteTagRow: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let draft: BibleReaderNoteDraft
    let authorize: () async throws -> Void
    @State private var suggestions = BibleReaderNoteTags()
    @State private var showingTags = false
    @State private var hasAccess = YouVersionAPI.hasPermission(YouVersionAPI.Users.readTagsPermission)

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 6) {
                Button {
                    showingTags = true
                } label: {
                    Label(NoteStrings.tag, systemImage: "plus.circle")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .overlay { Capsule().strokeBorder(viewModel.readerBorderPrimaryColor) }
                }
                .accessibilityIdentifier("notes.tags")
                ForEach(suggestions.suggestions(for: draft, selectedFirst: true), id: \.self) { label in
                    NoteTagButton(label: label, draft: draft)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .buttonStyle(.plain)
        .task(id: hasAccess) { await suggestions.load(for: draft) }
        .task {
            let changes = NotificationCenter.default.notifications(named: YouVersionPlatformConfiguration.authDataDidChangeNotification)
            for await _ in changes {
                hasAccess = YouVersionAPI.hasPermission(YouVersionAPI.Users.readTagsPermission)
                if !hasAccess {
                    suggestions = BibleReaderNoteTags()
                }
            }
        }
        .sheet(isPresented: $showingTags) {
            NoteTagPicker(draft: draft, suggestions: suggestions, hasAccess: hasAccess, authorize: authorize)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct NoteTagButton: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let label: String
    let draft: BibleReaderNoteDraft

    var body: some View {
        let selected = draft.tags.contains(label)
        Button {
            draft.toggleTag(label)
        } label: {
            HStack(spacing: 4) {
                if selected { Image(systemName: "checkmark") }
                Text(verbatim: label)
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(selected ? viewModel.readerCanvasPrimaryColor : viewModel.readerTextPrimaryColor)
            .background(selected ? viewModel.readerTextPrimaryColor : Color.clear, in: Capsule())
            .overlay { Capsule().strokeBorder(viewModel.readerBorderPrimaryColor) }
            .contentShape(Capsule())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct NoteTagPicker: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss
    let draft: BibleReaderNoteDraft
    let suggestions: BibleReaderNoteTags
    let hasAccess: Bool
    let authorize: () async throws -> Void
    @State private var input = ""

    private var label: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canAdd: Bool { BibleReaderNoteTags.isValidLabel(label) && !draft.tags.contains(label) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "tag")
                    .font(.title3)
                VStack(alignment: .leading) {
                    Text(NoteStrings.tags).font(.headline)
                    Text(viewModel.noteEditorReferenceTitle(for: draft)).font(.subheadline)
                }
                Spacer()
                Button(String.localized("done")) { dismiss() }
                    .frame(minHeight: 44)
            }
            HStack {
                TextField(NoteStrings.addTag, text: $input)
                    .textFieldStyle(.plain)
#if os(iOS)
                    .textInputAutocapitalization(.never)
#endif
                    .onSubmit(addTag)
                    .accessibilityIdentifier("notes.tagInput")
                Button(action: addTag) {
                    Label(NoteStrings.tag, systemImage: "plus.circle")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(viewModel.readerCanvasPrimaryColor, in: Capsule())
                }
                .disabled(!canAdd)
                .accessibilityIdentifier("notes.addTag")
            }
            .padding(8)
            .padding(.leading, 6)
            .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 8))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(suggestions.suggestions(for: draft), id: \.self) { label in
                        NoteTagButton(label: label, draft: draft)
                    }
                    if suggestions.isLoading {
                        ProgressView()
                    } else if suggestions.hasLoadFailed {
                        Button(String.localized("retry")) {
                            Task { await suggestions.load(for: draft) }
                        }
                    } else if !hasAccess && YouVersionPlatformConfiguration.isSignInEnabled {
                        Button(String.localized("signIn")) {
                            Task { try? await authorize() }
                        }
                    }
                }
            }
        }
        .padding(24)
        .buttonStyle(.plain)
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .background(viewModel.readerCanvasPrimaryColor)
    }

    private func addTag() {
        guard canAdd else {
            return
        }
        draft.toggleTag(label)
        input = ""
        dismiss()
    }
}

struct SavedNoteTags: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let tags: [String]

    var body: some View {
        Image(systemName: "tag")
            .accessibilityLabel([NoteStrings.tags, tags.formatted()].joined(separator: ", "))
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(tags.indices, id: \.self) { index in
                    Text(verbatim: tags[index])
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(viewModel.readerSurfaceTertiaryColor, in: Capsule())
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
    }
}
