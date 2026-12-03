import Foundation
import YouVersionPlatformCore

/// Resolves a Card recording through the temporary Bible.com chapter endpoint.
enum BibleCardAudioSource {
    /// Fetches and resolves the first playable recording, preferring the chapter's default recording.
    static func clip(for reference: BibleReference, session: URLSession = .shared) async throws -> BibleAudioClip? {
        guard reference.verseStart != nil else {
            return nil
        }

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
            return nil
        default:
            throw YouVersionAPIError.cannotDownload
        }

        let chapter = try JSONDecoder().decode(Chapter.self, from: data)
        guard chapter.versionId == reference.versionId, chapter.chapterUsfm == reference.chapterPassageId else {
            throw YouVersionAPIError.invalidResponse
        }
        let recordings = chapter.recordings.filter { $0.isDefault == true } +
            chapter.recordings.filter { $0.isDefault != true }
        return recordings.lazy.compactMap { recording -> BibleAudioClip? in
            guard let url = recording.mp3URL, url.scheme?.lowercased() == "https", url.host != nil else {
                return nil
            }
            return BibleAudioClip.resolve(
                reference: reference,
                url: url,
                cues: recording.verseTimings.map {
                    BibleAudioClip.Cue(passageID: $0.usfm, startSeconds: $0.startSeconds, endSeconds: $0.endSeconds)
                }
            )
        }.first
    }

    private struct Chapter: Decodable {
        let versionId: Int
        let chapterUsfm: String
        let recordings: [Recording]
    }

    private struct Recording: Decodable {
        let mp3URL: URL?
        let isDefault: Bool?
        let verseTimings: [Timing]

        private enum CodingKeys: String, CodingKey {
            case mp3URL = "mp3Url"
            case isDefault
            case verseTimings
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            mp3URL = try? container.decode(URL.self, forKey: .mp3URL)
            isDefault = try? container.decode(Bool.self, forKey: .isDefault)
            verseTimings = (try? container.decode([Timing].self, forKey: .verseTimings)) ?? []
        }
    }

    private struct Timing: Decodable {
        let usfm: String
        let startSeconds: TimeInterval
        let endSeconds: TimeInterval
    }
}
