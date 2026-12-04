import Foundation
import YouVersionPlatformCore

/// Resolves recordings through the temporary Bible.com chapter endpoint.
package enum BibleAudioSource {
    /// Fetches and resolves the first playable recording, preferring the chapter's default recording.
    static func clip(for reference: BibleReference, session: URLSession = .shared) async throws -> BibleAudioClip? {
        guard reference.verseStart != nil else {
            return nil
        }

        return try await recordings(for: reference, session: session).lazy.compactMap { recording in
            BibleAudioClip.resolve(reference: reference, url: recording.url, cues: recording.cues)
        }.first
    }

    /// Returns chapter recordings in playback preference order. The Platform catalog and
    /// chapter resource can replace this lookup once the audio API is available.
    package static func recordings(for reference: BibleReference, session: URLSession = .shared) async throws -> [BibleAudioRecording] {
        var components = URLComponents(string: "https://www.bible.com/api/bible/audio")
        components?.queryItems = [
            URLQueryItem(name: "usfm", value: reference.chapterPassageId),
            URLQueryItem(name: "versionId", value: String(reference.versionId))
        ]
        guard let url = components?.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpShouldHandleCookies = false
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw YouVersionAPIError.invalidResponse
        }

        switch response.statusCode {
        case 200:
            break
        case 204, 404:
            return []
        default:
            throw YouVersionAPIError.cannotDownload
        }

        let chapter = try JSONDecoder().decode(Chapter.self, from: data)
        guard chapter.versionId == reference.versionId, chapter.chapterUsfm == reference.chapterPassageId else {
            throw YouVersionAPIError.invalidResponse
        }
        let recordings = chapter.recordings.filter { $0.isDefault == true } +
            chapter.recordings.filter { $0.isDefault != true }
        return recordings.compactMap { recording in
            guard let url = recording.mp3URL, url.scheme?.lowercased() == "https", url.host != nil else {
                return nil
            }
            return BibleAudioRecording(
                id: recording.id.map(String.init) ?? url.absoluteString,
                title: recording.title,
                publisherName: recording.publisherName,
                isDramatized: recording.isDramatized,
                url: url,
                cues: recording.verseTimings.map {
                    BibleAudioClip.Cue(passageID: $0.usfm, startSeconds: $0.startSeconds, endSeconds: $0.endSeconds)
                }
            )
        }
    }

    private struct Chapter: Decodable {
        let versionId: Int
        let chapterUsfm: String
        let recordings: [Recording]
    }

    private struct Recording: Decodable {
        let id: Int?
        let title: String?
        let publisherName: String?
        let mp3URL: URL?
        let isDefault: Bool?
        let isDramatized: Bool
        let verseTimings: [Timing]

        private enum CodingKeys: String, CodingKey {
            case id, title, publisherName
            case mp3URL = "mp3Url"
            case isDefault, isDramatized
            case verseTimings
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try? container.decode(Int.self, forKey: .id)
            title = try? container.decode(String.self, forKey: .title)
            publisherName = try? container.decode(String.self, forKey: .publisherName)
            mp3URL = try? container.decode(URL.self, forKey: .mp3URL)
            isDefault = try? container.decode(Bool.self, forKey: .isDefault)
            isDramatized = (try? container.decode(Bool.self, forKey: .isDramatized)) ?? false
            verseTimings = (try? container.decode([Timing].self, forKey: .verseTimings)) ?? []
        }
    }

    private struct Timing: Decodable {
        let usfm: String
        let startSeconds: TimeInterval
        let endSeconds: TimeInterval
    }
}
