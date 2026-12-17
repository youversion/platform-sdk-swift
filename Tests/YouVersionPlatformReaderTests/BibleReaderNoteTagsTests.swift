import Foundation
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader

@MainActor
struct BibleReaderNoteTagsTests {
    private let verse = BibleReference(versionId: 111, bookId: "ROM", chapter: 5, verse: 2)

    @Test
    func createIncludesSelectedLabelsAndChangesRetryIdentityOnlyAfterAnEdit() async {
        var requests: [YouVersionNoteCreateRequest] = []
        let draft = BibleReaderNoteDraft(references: [verse], referenceTitle: "", account: nil, currentAccount: { nil }) { request in
            requests.append(request)
            throw URLError(.timedOut)
        }
        draft.toggleTag("promise")
        #expect(draft.hasChanges)
        #expect(!draft.canSave)
        draft.content = "Reflection"
        #expect(await draft.save() == false)
        #expect(await draft.save() == false)
        draft.toggleTag("promise")
        #expect(await draft.save() == false)
        #expect(requests.first?.tags == ["promise"])
        #expect(requests.last?.tags == nil)
        #expect(Set(requests.map(\.requestID)).count == 2)
        draft.invalidate()
        #expect(draft.tags.isEmpty)
    }

    @Test
    func editsOmitUnchangedLabelsReplaceOnlyTagsAndClearTheLastOne() async throws {
        var patches: [[String: Any]] = []
        let draft = BibleReaderNoteDraft(
            references: [verse], referenceTitle: "", savedNotes: [try note()], account: nil, currentAccount: { nil },
            updateNote: { _, update in
                let data = try JSONEncoder().encode(update)
                patches.append(try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]))
            }
        )
        draft.edit(noteID: "original")
        #expect(draft.tags == ["obedience", "love"])
        draft.toggleTag("obedience")
        draft.toggleTag("obedience")
        #expect(!draft.hasChanges)
        draft.content = "Edited"
        #expect(await draft.save())
        #expect(patches.last?.keys.sorted() == ["content"])
        draft.content = "Original"
        draft.toggleTag("obedience")
        #expect(await draft.save())
        #expect(patches.last?.keys.sorted() == ["tags"])
        #expect(patches.last?["tags"] as? [String] == ["love"])
        draft.toggleTag("love")
        #expect(await draft.save())
        #expect(patches.last?["tags"] is NSNull)
    }

    @Test
    func pagesMergeWithNoteLabelsAndStopOnRepeatedToken() async throws {
        let draft = BibleReaderNoteDraft(references: [verse], referenceTitle: "", savedNotes: [try note()], account: nil, currentAccount: { nil })
        draft.toggleTag("new")
        let tags = BibleReaderNoteTags()
        var tokens: [String?] = []
        await tags.load(for: draft, hasAccess: { true }) { token in
            tokens.append(token)
            return try page(token == nil ? "promise" : "love")
        }
        #expect(tags.hasLoadFailed)
        #expect(tokens == [nil, "next"])
        #expect(tags.suggestions(for: draft, selectedFirst: true) == ["new", "promise", "love", "obedience"])
        #expect(tags.suggestions(for: draft) == ["promise", "love", "obedience", "new"])
    }

    @Test
    func inaccessibleOrFailedSuggestionsDoNotBlockManualTags() async {
        let draft = BibleReaderNoteDraft(references: [verse], referenceTitle: "", account: nil, currentAccount: { nil })
        let tags = BibleReaderNoteTags()
        await tags.load(for: draft, hasAccess: { false }) { _ in
            Issue.record("Unexpected tag request")
            return try page("hidden")
        }
        await tags.load(for: draft, hasAccess: { true }) { _ in throw URLError(.timedOut) }
        #expect(tags.hasLoadFailed)
        draft.toggleTag("manual")
        draft.content = "Reflection"
        #expect(draft.canSave)
        await tags.load(for: draft, hasAccess: { true }) { _ in
            draft.invalidate()
            return try page("hidden")
        }
        #expect(tags.suggestions(for: draft).isEmpty)
    }

    @Test
    func suggestionsExcludeInvalidLabelsAndRetryAfterPermissionFailure() async {
        let draft = BibleReaderNoteDraft(references: [verse], referenceTitle: "", account: nil, currentAccount: { nil })
        let tags = BibleReaderNoteTags()
        await tags.load(for: draft, hasAccess: { true }) { token in
            guard token == nil else {
                throw YouVersionAPIError.notPermitted
            }
            return try page("hidden")
        }
        #expect(tags.hasLoadFailed)
        #expect(tags.suggestions(for: draft).isEmpty)
        await tags.load(for: draft, hasAccess: { true }) { _ in
            let json = #"{"data":[{"label":"a,b","status":"private","passages":[]},{"label":"hope","status":"private","passages":[]}]}"#
            return try JSONDecoder().decode(YouVersionTagCollection.self, from: Data(json.utf8))
        }
        #expect(!tags.hasLoadFailed)
        #expect(tags.suggestions(for: draft) == ["hope"])
    }

    @Test(arguments: [false, true])
    func supersededLoadCannotReplaceNewerSuggestions(fails: Bool) async {
        let draft = BibleReaderNoteDraft(references: [verse], referenceTitle: "", account: nil, currentAccount: { nil })
        let tags = BibleReaderNoteTags()
        await tags.load(for: draft, hasAccess: { true }) { _ in
            await tags.load(for: draft, hasAccess: { true }) { _ in
                let json = #"{"data":[{"label":"latest","status":"private","passages":[]}]}"#
                return try JSONDecoder().decode(YouVersionTagCollection.self, from: Data(json.utf8))
            }
            if fails {
                throw YouVersionAPIError.notPermitted
            }
            return try page("stale")
        }
        #expect(tags.suggestions(for: draft) == ["latest"])
        #expect(!tags.hasLoadFailed)
        #expect(!tags.isLoading)
    }

    private func note() throws -> YouVersionNote {
        let json = #"{"id":"original","content":"Original","status":"private","tags":["obedience","love"]}"#
        return try JSONDecoder().decode(YouVersionNote.self, from: Data(json.utf8))
    }

    private func page(_ label: String) throws -> YouVersionTagCollection {
        let json = #"{"data":[{"label":"\#(label)","status":"private","passages":[]}],"next_page_token":"next"}"#
        return try JSONDecoder().decode(YouVersionTagCollection.self, from: Data(json.utf8))
    }
}
