![Platform Swift SDK](./assets/github-swift-sdk-banner.png)

![Platform](https://img.shields.io/badge/Platform-IOS-red)
[![License](https://img.shields.io/badge/license-Apache-blue.svg)](LICENSE)
[![Coverage](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/youversion/platform-sdk-swift/badges/coverage.json)](./CONTRIBUTING.md#code-coverage)

# YouVersion Platform SDK for Swift

A Swift SDK for integrating with the YouVersion Platform, to display Bible content and implement user authentication in iOS, iPadOS, and other platforms where Swift can run.


## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Getting Started](#getting-started)
- [Usage](#usage)
  - [Displaying Scripture in SwiftUI](#displaying-scripture-in-swiftui)
  - [Bible Reader](#bible-reader)
  - [Implementing Sign In](#implementing-sign-in)
  - [Fetching User Data](#fetching-user-data)
  - [Displaying Verse of the Day](#displaying-verse-of-the-day)
  - [Finding Verse Images](#finding-verse-images)
- [Sample App](#sample-app)
- [For Different Use Cases](#-for-different-use-cases)
- [Documentation](#documentation)
- [Contributing](#contributing)
- [Support](#support)
- [License](#license)

## Features

- 📖 **Scripture Display** - Easy-to-use SwiftUI components for displaying Bible verses with `BibleTextView` and `BibleCardView`
- 📖 **Bible Reader** - A complete Bible reading experience inside your app with `BibleReaderView`
- 🔐 **User Authentication** - Optional "Sign In with YouVersion" integration using `SignInWithYouVersionButton` or the built-in `SignInWithYouVersionView`, with a top-level toggle to disable all sign-in UI
- 🌅 **Verse of the Day** - Built-in `VotdView` component and API access to VOTD data

## Requirements

- iOS 17+ / iPadOS 17+
- A YouVersion Platform API key ([Register here](https://platform.youversion.com/))

## Installation

The SDK is distributed through Swift Package Manager.

1. In Xcode, open your app project, then select the menu **File → Add Package Dependencies**
2. Enter the package URL: `https://github.com/youversion/platform-sdk-swift.git`
3. Select `platform-sdk-swift` from the search results.
4. Click **Add Package**
5. Click **Add Package** on the next dialog.

Or add it to your `Package.swift` file:

```swift
dependencies: [
    .package(url: "https://github.com/youversion/platform-sdk-swift.git", from: "5.0.0")
]
```

## Getting Started

1. **Get Your App Key**: Register your app with [YouVersion Platform](https://platform.youversion.com/) to acquire an app key
2. **Configure the SDK**: Add the following to your app's initialization:

```swift
import SwiftUI
import YouVersionPlatform

@main
struct YourApp: App {
    init() {
        YouVersionPlatformConfiguration.configure(
            appKey: "YOUR_APP_KEY_HERE",
            appName: "Your App Name",
            isSignInEnabled: true,                // set to false to suppress all sign-in UI
            signInPromptMessage: "Sign in to see your YouVersion highlights."  // optional
        )
    }
    var body: some Scene {...
}
```

## Usage

### Displaying Scripture in SwiftUI

Display a single verse:
```swift
import YouVersionPlatform

struct DemoView: View {
    var body: some View {
        BibleTextView(
            BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 16)
        )
    }
}
```

Display a verse range:
```swift
import YouVersionPlatform

struct DemoView: View {
    var body: some View {
        BibleTextView(
            BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verseStart: 16, verseEnd: 20)
        )
    }
}
```

Or display a full chapter:
```swift
import YouVersionPlatform

struct DemoView: View {
    var body: some View {
        BibleTextView(
            BibleReference(versionId: 3034, bookId: "JHN", chapter: 3)
        )
    }
}
```

> **Note**: For longer passages, wrap `BibleTextView` in a `ScrollView`. 

The SDK automatically fetches Scripture from YouVersion servers and maintains a local cache for improved performance.

### Bible Reader

Displays a full Bible reading experience, very similar to the YouVersion Bible app, ready to be added as a tab in your app.

To restore the passage the user was last viewing (or open to John 1 the first time):

```swift
BibleReaderView.restoringLastPassage()
```

Play opens the focused Lyrics view by default. Use `.audioMode(.drawer)` to keep the chapter visible with playback controls below it. Tap the caret or swipe down on the drawer to collapse it while playback continues. Tap the toolbar icon to reopen it.

```swift
BibleReaderView.restoringLastPassage()
    .audioMode(.drawer)
```

For timed recordings, Read Along marks the current verse in the leading margin. On iOS 17 it marks the containing text block. Scrolling away suspends following until the marker returns to view or you seek. Both modes support `.audioBibleSelection(_:)` to customize which recordings are available.

To open to a specific passage:

```swift
BibleReaderView(
    reference: BibleReference(versionId: 3034, bookId: "PSA", chapter: 23)
)
```

When the reference names a verse, the reader shows only that verse range by default. Pass `showsFullChapter: true` to show the whole chapter scrolled to the verse instead:

```swift
BibleReaderView(
    reference: BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 16),
    showsFullChapter: true
)
```

#### Reader navigation placement

The reader places its navigation (the book and chapter and Bible version buttons) opposite the host's horizontal tab bar on iOS 18 and later. When horizontal tab placement is absent or unavailable, including iOS 17, it defaults to the bottom. Set a fallback preference with a modifier:

```swift
BibleReaderView.restoringLastPassage()
    .navigationPlacement(.topBar)
```

Use `.topBar` for a reader inside a bottom `TabView` on iOS 17. On newer systems, detected tab placement takes precedence.

The reader does not create a `NavigationStack`. For a stack dedicated to the reader, use `.usingNavigationStack(.justForReader)`. This lets the reader show native actions in a vertical toolbar (e.g. on iPhone Duo) and hide the unused horizontal navigation bar:

```swift
NavigationStack {
    BibleReaderView.restoringLastPassage()
        .usingNavigationStack(.justForReader)
}
```

If your stack has its own navigation title, Back button, or toolbar items, use `.usingNavigationStack(.shared)` to add native reader actions while preserving your bar's visibility and minimization settings. Apply it without adding another stack. The default, `.none`, uses only custom reader controls and leaves any host navigation bar untouched. See [Reader Navigation](docs/reader-navigation-guide.md) for configuration details.

#### Navigating the reader from elsewhere in your app

To move the reader to a new passage from another screen — for example, a "Read" button in a different tab — share a `BibleReaderNavigation` object and call `request(_:showsFullChapter:)`. This sets the passage the reader moves to; bringing the reader on screen (switching tabs, pushing it) is still up to your app. The reader moves in place; you don't recreate it.

```swift
@State private var readerNavigation = BibleReaderNavigation()
@State private var selectedTab = Tab.home

var body: some View {
    TabView(selection: $selectedTab) {
        HomeView(onReadTap: { reference in
            readerNavigation.request(reference, showsFullChapter: true)
            selectedTab = .bible            // bring the reader on screen
        })
        .tabItem { Label("Home", systemImage: "house") }
        .tag(Tab.home)

        BibleReaderView.restoringLastPassage(readerNavigation: readerNavigation)
            .tabItem { Label("Bible", systemImage: "book.closed") }
            .tag(Tab.bible)
    }
}
```

To focus a verse — moving to its full chapter and dimming the other verses — call `focusReference(_:)`. The focus clears when the user scrolls, taps a verse, or navigates away. This is available on iOS 18 and later.

```swift
if #available(iOS 18.0, *) {
    readerNavigation.focusReference(reference)
}
```

To intercept verse taps instead of opening the verse drawer:

```swift
BibleReaderView.restoringLastPassage(
    onVerseTap: { reference in
        // Handle the tapped verse reference
    }
)
```

#### Disabling Sign-In

By default, tapping a verse opens the verse drawer. Highlight and Save can prompt users to sign in. To hide these actions and disable sign-in UI, set `isSignInEnabled` to `false` during configuration:

```swift
YouVersionPlatformConfiguration.configure(
    appKey: "YOUR_APP_KEY_HERE",
    isSignInEnabled: false
)
```

When sign-in is disabled, the verse drawer hides Highlight and Save. Copy, Share and custom actions remain available. You can also provide an `onVerseTap` closure to handle verse interactions yourself.

#### Highlight Permissions

When BibleReaderView needs permission to save highlights to YouVersion, 
it requests that permission either by starting the sign in process with that permission included, 
or by requesting an additional permission via `requestDataExchange()`. 

Apps that need to start the same permission flow themselves can do it like this:

```swift
let session = DataExchangeSession(contextProvider: contextProvider)
_ = try await session.requestDataExchange(permissions: ["highlights"])
let hasHighlightsPermission = YouVersionAPI.hasPermission("highlights")
```

#### Filtering Available Languages

By default, the version picker offers Bible versions in every available language. To restrict it to a specific set of languages, pass `permittedLanguageTags` during configuration. For example, to make only English versions available:

```swift
YouVersionPlatformConfiguration.configure(
    appKey: "YOUR_APP_KEY_HERE",
    permittedLanguageTags: ["en"]
)
```

Tags follow [BCP 47](https://www.rfc-editor.org/rfc/bcp/bcp47.txt) (e.g. `"en"` for English, `"es"` for Spanish). When the resulting list contains versions in only one language, the language button in the version picker is hidden automatically.

#### Filtering Available Versions

To restrict the version picker to a specific set of Bible versions, pass `permittedVersionIds` during configuration:

```swift
YouVersionPlatformConfiguration.configure(
    appKey: "YOUR_APP_KEY_HERE",
    permittedVersionIds: [12, 111, 1588]
)
```

IDs are the YouVersion Bible version IDs (e.g. `111` for NIV, `1588` for AMP). Combines with `permittedLanguageTags` — a version must satisfy both filters to be shown.

To make every otherwise available version selectable except for specific versions, pass `excludedVersionIds`:

```swift
YouVersionPlatformConfiguration.configure(
    appKey: "YOUR_APP_KEY_HERE",
    excludedVersionIds: [4212]
)
```

Excluded IDs are omitted from SDK-managed version selection, restored selections, and automatic fallbacks. Exclusion takes precedence when an ID appears in both `permittedVersionIds` and `excludedVersionIds`.


### Implementing Sign In

The SDK provides two levels of sign-in integration:

#### Built-in Sign-In (via BibleReaderView)

When `isSignInEnabled` is `true` (the default), the `BibleReaderView` handles sign-in automatically. 
Set `appName` and an optional `signInPromptMessage` during configuration to customize the sign-in sheet:

```swift
YouVersionPlatformConfiguration.configure(
    appKey: "YOUR_APP_KEY_HERE",
    appName: "Your App Name",
    signInPromptMessage: "Sign in to see your YouVersion highlights."
)
```

#### Custom Sign-In Flow

For full control, use `SignInWithYouVersionButton` or call the API directly.

First, create a helper class for presentation context:

```swift
import AuthenticationServices

class ContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            return ASPresentationAnchor()
        }
        return window
    }
}
```

In the header of your SwiftUI view, store a strong reference to the `ContextProvider`:
```swift
@State private var contextProvider = ContextProvider() // Store a strong reference
```

Add the "Sign In" button to your SwiftUI view:

```swift
SignInWithYouVersionButton {
    Task {
        do {
            let result = try await YouVersionAPI.Users.signIn(
                permissions: [.profile, .email],
                contextProvider: contextProvider
            )
            // The user is logged in and you have an access token at result.accessToken!
            // You may now call the YouVersion Platform APIs which require authentication.
        } catch {
            print(error)
        }
    }
}
```

You can also present the SDK's `SignInWithYouVersionView` directly in your own sheet or navigation flow:

```swift
SignInWithYouVersionView(
    onSignIn: { /* trigger your sign-in logic */ },
    onDismiss: { /* dismiss the sheet */ }
)
```

> **Note**: The SDK stores the access token locally and persists it across app launches.
Deleting or losing the access token is the equivalent of "logging out".

### Fetching User Data

Retrieve information about the authenticated user:

```swift
// Implementation TBD - this information will be included in response tokens in the future.
```

### Displaying Verse of the Day

Use the built-in VOTD component:

```swift
import YouVersionPlatform

struct ContentView: View {
    var body: some View {
        VotdView()
    }
}
```

Or fetch VOTD data for custom UI:

```swift
let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date())!
let votd = try await YouVersionAPI.VOTD.verseOfTheDay(dayOfYear: dayOfYear)
// Use votd.reference with BibleTextView
```

Pass language ranges to also get the day's verse art. `imageID` is `nil` when you omit them or no art matches. Use `versesOfTheDay(languageRanges:)` to get the whole year:

```swift
let votd = try await YouVersionAPI.VOTD.verseOfTheDay(dayOfYear: dayOfYear, languageRanges: ["en"])
if let imageID = votd.imageID {
    let image = try await YouVersionAPI.Images.image(id: imageID)
    print(image.url, image.attribution)
}
```

### Finding Verse Images

Find artwork for a passage and language. Results include the image URL and attribution:

```swift
let page = try await YouVersionAPI.Images.images(
    passageID: "JHN.3.16",
    languageRanges: ["en"]
)
if let image = page.images.first {
    print(image.url, image.attribution)
}
```

Search for artwork by keyword and resolve an image hit to its full metadata:

```swift
let results = try await YouVersionAPI.Search.unified(
    matching: "love", bibleID: 111, languageRanges: ["en"], fields: ["images"]
)
if let hit = results.images.first {
    let image = try await YouVersionAPI.Images.image(id: hit.id)
    print(image.url, image.attribution)
}
```

To page through every image hit, send each `nextPageToken` back with the same query, Bible ID, and page size:

```swift
var pageToken: String?
repeat {
    let page = try await YouVersionAPI.Search.images(
        query: "love", bibleID: 111, pageSize: 25, pageToken: pageToken
    )
    for hit in page.images {
        print(hit.id, hit.passageID)
    }
    pageToken = page.nextPageToken
} while pageToken != nil
```

## Sample App

Explore the [Examples directory](./Examples) for a complete sample app demonstrating:
- Scripture display with various reference types
- User authentication flows
- VOTD integration
- Best practices for token storage

To run the sample app:
1. Open `platform-sdk-swift` directory in Xcode
2. Select the `SampleApp` scheme
3. Build and run on simulator or device

## 🎯 For Different Use Cases

### 📱 Swift SDK

Building an iOS or iPadOS application? This Swift SDK provides native SwiftUI components including `BibleTextView`, `VotdView`, and `SignInWithYouVersionButton` with full Swift Package Manager support and modern async/await APIs.

### 🔧 API Integration

Need direct access to YouVersion Platform APIs? See [our comprehensive API documentation](https://developers.youversion.com/overview) for advanced integration patterns and REST endpoints.

### 🤖 LLM Integration

Building AI applications with Bible content? Access YouVersion's LLM-optimized endpoints and structured data designed for language models. See [our LLM documentation](https://developers.youversion.com/for-llms) for details.

## Documentation

- [API Documentation](https://developers.youversion.com/overview) - Complete API reference
- [LLM Integration Guide](https://developers.youversion.com/for-llms) - AI/ML integration docs
- [Sample Code](./Examples) - Working examples and best practices

## Contributing

We welcome contributions! Please see our [Contributing Guide](./CONTRIBUTING.md) for details on development setup, code style, and the pull request process.

## Support

- **Issues**: [GitHub Issues](https://github.com/youversion/platform-sdk-swift/issues)
- **Questions**: Open a [discussion](https://github.com/youversion/platform-sdk-swift/discussions)
- **Platform Support**: [YouVersion Platform](https://platform.youversion.com/)

## License

This SDK is licensed under the Apache License 2.0. See [LICENSE](./LICENSE) for details.

---

Made with ❤️ by [YouVersion](https://www.youversion.com)
