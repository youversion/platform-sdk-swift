import SwiftUI
import YouVersionPlatform

struct ContentCollectionsView: View {
    let language: ContentLanguage
    @Environment(\.locale) private var locale
    @State private var collections: [ContentCollection] = []
    @State private var availableVideos: [YouVersionVideo] = []
    @State private var errorMessage: String?
    @State private var isLoading = true
    @State private var retryID = UUID()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if let errorMessage {
                    ContentUnavailableView {
                        Label("Unable to load collections", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Retry") { retryID = UUID() }
                    }
                }
                if isLoading && collections.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if collections.isEmpty {
                    if errorMessage == nil {
                        ContentUnavailableView("No collections available", systemImage: "play.rectangle")
                    }
                } else {
                    if let featured = collections.first {
                        Text("Featured").font(.title3.bold())
                        NavigationLink {
                            ContentCollectionView(collection: featured.playlist, language: language, availableVideos: availableVideos)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ContentCollectionThumbnailView(videoID: featured.playlist.videoIDs?.first, language: language, showsPlayIndicator: true)
                                Text(featured.playlist.title ?? String(localized: "Collection", locale: locale)).font(.headline)
                                if let total = featured.playlist.total {
                                    Text("\(total) videos").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Text("All collections").font(.title3.bold())
                    ForEach(collections, id: \.id) { collection in
                        NavigationLink {
                            ContentCollectionView(collection: collection.playlist, language: language, availableVideos: availableVideos)
                        } label: {
                            HStack(spacing: 12) {
                                ContentCollectionThumbnailView(videoID: collection.playlist.videoIDs?.first, language: language)
                                    .frame(width: 112)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(collection.playlist.title ?? String(localized: "Collection", locale: locale)).font(.headline)
                                    if let total = collection.playlist.total {
                                        Text("\(total) videos").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .task(id: retryID) { await loadCollections() }
    }

    private func loadCollections() async {
        guard collections.isEmpty || errorMessage != nil else {
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var loadedVideos: [YouVersionVideo] = []
            var pageToken: String?
            var visitedTokens: Set<String> = []
            repeat {
                if let pageToken {
                    guard visitedTokens.insert(pageToken).inserted else {
                        throw YouVersionAPIError.invalidResponse
                    }
                }
                let page = try await YouVersionAPI.Videos.videos(forLanguageTag: language.tag, pageSize: 99, pageToken: pageToken)
                try Task.checkCancellation()
                loadedVideos += page.videos
                pageToken = page.nextPageToken
            } while pageToken != nil
            let organizationIDs = Set(loadedVideos.compactMap(\.organizationID))
            let result = await publisherCollections(organizationIDs: organizationIDs)
            try Task.checkCancellation()
            availableVideos = loadedVideos
            errorMessage = result.errorMessage
            collections = Dictionary((collections + result.collections).map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest }).values.sorted {
                ($0.playlist.title ?? "").localizedStandardCompare($1.playlist.title ?? "") == .orderedAscending
            }
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    private func publisherCollections(organizationIDs: Set<String>) async -> (collections: [ContentCollection], errorMessage: String?) {
        let languageTag = language.tag
        return await withTaskGroup(of: ([ContentCollection], String?).self) { group in
            for organizationID in organizationIDs {
                group.addTask {
                    var loaded: [ContentCollection] = []
                    do {
                        var pageToken: String?
                        var visitedTokens: Set<String> = []
                        repeat {
                            if let pageToken {
                                guard visitedTokens.insert(pageToken).inserted else {
                                    throw YouVersionAPIError.invalidResponse
                                }
                            }
                            let page = try await YouVersionAPI.Videos.playlists(
                                organizationID: organizationID, forLanguageTag: languageTag, pageSize: "99", pageToken: pageToken
                            )
                            try Task.checkCancellation()
                            loaded += try page.playlists.map { playlist in
                                guard let id = playlist.id else {
                                    throw YouVersionAPIError.invalidResponse
                                }
                                return ContentCollection(id: "\(organizationID)/\(id)", playlist: playlist)
                            }
                            pageToken = page.nextPageToken
                        } while pageToken != nil
                        return (loaded, nil)
                    } catch {
                        return (loaded, error.localizedDescription)
                    }
                }
            }
            return await group.reduce(into: (collections: [], errorMessage: nil)) { result, publisher in
                result.collections += publisher.0
                result.errorMessage = result.errorMessage ?? publisher.1
            }
        }
    }

}

struct ContentVideoThumbnailView: View {
    let videoID: String?
    let language: ContentLanguage
    var showsPlayIndicator = false
    var video: YouVersionVideo?
    @State private var loadedVideo: YouVersionVideo?
    @State private var errorMessage: String?
    @State private var retryID = UUID()

    var body: some View {
        Group {
            if let errorMessage {
                placeholder.overlay {
                    Button { retryID = UUID() } label: {
                        Image(systemName: "arrow.clockwise")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Retry loading thumbnail")
                    .accessibilityHint(errorMessage)
                }
            } else {
                AsyncImage(url: (video ?? loadedVideo)?.thumbnail?.url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                            .overlay(alignment: .bottomLeading) {
                                if showsPlayIndicator {
                                    Image(systemName: "play.circle.fill")
                                        .font(.largeTitle)
                                        .foregroundStyle(.white)
                                        .shadow(radius: 2)
                                        .padding(12)
                                        .accessibilityHidden(true)
                                }
                            }
                    } else {
                        placeholder.overlay {
                            if phase.error != nil {
                                Button { retryID = UUID() } label: {
                                    Image(systemName: "arrow.clockwise").frame(minWidth: 44, minHeight: 44)
                                }
                                .accessibilityLabel("Retry loading thumbnail")
                            } else if video == nil && loadedVideo == nil && videoID != nil {
                                ProgressView()
                            } else {
                                Image(systemName: "play.fill").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .id(retryID)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .secondarySystemBackground))
        .clipShape(.rect(cornerRadius: 12))
        .task(id: retryID) {
            guard let videoID, video == nil && loadedVideo == nil else {
                return
            }
            errorMessage = nil
            do {
                let resolved = try await YouVersionAPI.Videos.video(id: videoID, size: "card", forLanguageTag: language.tag)
                try Task.checkCancellation()
                loadedVideo = resolved
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    private var placeholder: some View {
        Color(uiColor: .secondarySystemBackground)
            .aspectRatio((video ?? loadedVideo)?.displayAspectRatio ?? 16.0 / 9, contentMode: .fit)
    }
}

private struct ContentCollectionThumbnailView: View {
    let videoID: String?
    let language: ContentLanguage
    var showsPlayIndicator = false

    var body: some View {
        ContentVideoThumbnailView(videoID: videoID, language: language, showsPlayIndicator: showsPlayIndicator)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .padding(.horizontal, 10)
                    .offset(y: -5)
            }
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(uiColor: .quaternarySystemFill))
                    .padding(.horizontal, 18)
                    .offset(y: -10)
            }
            .padding(.top, 10)
    }
}

private struct ContentCollection: Identifiable {
    let id: String
    let playlist: YouVersionVideoPlaylist
}
