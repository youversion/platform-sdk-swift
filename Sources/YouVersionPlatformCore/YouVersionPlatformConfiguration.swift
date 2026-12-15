import Foundation

public struct YouVersionPlatformConfiguration {
    nonisolated(unsafe) public private(set) static var appKey: String?
    nonisolated(unsafe) public private(set) static var apiHost = "api.youversion.com"

    /// The name of the host app, shown in sign-in dialogs.
    nonisolated(unsafe) public private(set) static var appName: String?

    /// A message explaining why the user should sign in, displayed on the sign-in sheet.
    nonisolated(unsafe) public private(set) static var signInPromptMessage: String?

    /// When `false`, all sign-in prompts and sign-in/sign-out UI are suppressed.
    /// Defaults to `true`.
    nonisolated(unsafe) public private(set) static var isSignInEnabled = true

    @MainActor package private(set) static var shouldAutomaticallyConfigureBibleAudioSession = true

    /// When set, only Bible versions whose `languageTag` is in this set are made available
    /// in the version picker UI and other version listings. When `nil` (the default), versions
    /// in all languages are available. Tags follow BCP 47 (e.g. `"en"` for English).
    nonisolated(unsafe) public private(set) static var permittedLanguageTags: Set<String>?

    /// When set, only Bible versions whose `id` is in this set are made available in the
    /// version picker UI and other version listings. When `nil` (the default), all versions
    /// are available. Combines with ``permittedLanguageTags`` — a version must satisfy both
    /// filters to be available.
    nonisolated(unsafe) public private(set) static var permittedVersionIds: Set<Int>?

    /// Bible version IDs that should not be made available in the version picker UI,
    /// restored selections, or automatic fallbacks. When empty, no versions are excluded.
    /// Exclusion takes precedence over ``permittedVersionIds``.
    nonisolated(unsafe) public private(set) static var excludedVersionIds: Set<Int> = []

    private static let installIdKey = "YouVersionPlatformInstallID"
    nonisolated(unsafe) public private(set) static var installId: String?

    private static let accessTokenKey = "YouVersionPlatformAccessToken"
    private static let refreshTokenKey = "YouVersionPlatformRefreshToken"
    private static let idTokenKey = "YouVersionPlatformIDToken"
    private static let expiryDateKey = "YouVersionPlatformExpiryDate"
    private static let permissionsKey = "YouVersionPlatformDataExchangePermissions"

    /// Posted on the main actor after sign-in, sign-out, or a known account change and after highlights reset.
    public static let authStateDidChangeNotification = Notification.Name("YouVersionPlatformAuthStateDidChange")
    /// Credentials or permissions changed, including reauthorization while already signed in.
    package static let authDataDidChangeNotification = Notification.Name("YouVersionPlatformAuthDataDidChange")

    @MainActor private(set) static var authSessionGeneration = 0

    @available(*, deprecated, message: "Use hasPermission(_:) instead.")
    static var permissionEnums: [SignInWithYouVersionPermission] {
        storedPermissions.compactMap { SignInWithYouVersionPermission(rawValue: $0) }
    }

    static var storedPermissions: [String] {
        UserDefaults.standard
            .stringArray(forKey: permissionsKey) ?? []
    }

    @MainActor
    public static func configure(
        appKey: String?,
        apiHost: String? = nil,
        appName: String? = nil,
        isSignInEnabled: Bool = true,
        signInPromptMessage: String? = nil,
        permittedLanguageTags: Set<String>? = nil,
        permittedVersionIds: Set<Int>? = nil,
        excludedVersionIds: Set<Int> = []
    ) {
        let defaults = UserDefaults.standard

        Self.appKey = appKey

        // Setting apiHost is really only for YVP development use:
        if let apiHost {
            Self.apiHost = apiHost
        }

        Self.appName = appName
        Self.isSignInEnabled = isSignInEnabled
        Self.signInPromptMessage = signInPromptMessage
        Self.permittedLanguageTags = permittedLanguageTags
        Self.permittedVersionIds = permittedVersionIds
        Self.excludedVersionIds = excludedVersionIds

        // Create and save an Install ID if it's not present
        if let existing = defaults.string(forKey: installIdKey) {
            Self.installId = existing
        } else {
            let newId = UUID().uuidString
            defaults.set(newId, forKey: installIdKey)
            Self.installId = newId
        }
    }
    
    /// Controls automatic audio session configuration for Bible playback. Defaults to enabled.
    /// When enabled, Bible playback sets the category to playback if the host's session has
    /// the system's default category, mode, and category options.
    /// Pass `false` before starting Bible playback to leave configuration to the host app.
    @MainActor
    public static func automaticallyConfigureAudio(_ isEnabled: Bool) {
        shouldAutomaticallyConfigureBibleAudioSession = isEnabled
    }

    @MainActor
    public static func configureSignIn(appName: String, signInPromptMessage: String? = nil) {
        Self.appName = appName
        Self.signInPromptMessage = signInPromptMessage
        Self.isSignInEnabled = true
    }

    @MainActor
    public static func saveAuthData(
        accessToken: String?,
        refreshToken: String?,
        idToken: String?,
        expiryDate: Date?,
        permissions: [String]? = nil
    ) {
        let previousAuthData = Self.authData
        let previousPermissions = storedPermissions
        let previousUserID = YouVersionAPI.Users.currentUserId
        UserDefaults.standard.set(accessToken, forKey: accessTokenKey)
        UserDefaults.standard.set(refreshToken, forKey: refreshTokenKey)
        UserDefaults.standard.set(idToken, forKey: idTokenKey)
        UserDefaults.standard.set(expiryDate, forKey: expiryDateKey)
        let currentUserID = YouVersionAPI.Users.currentUserId
        let didReplaceAccount = previousUserID != nil && currentUserID != nil && previousUserID != currentUserID
        let didChangeSession = (previousAuthData != nil) != (accessToken != nil) || didReplaceAccount
        if didChangeSession || accessToken == nil {
            UserDefaults.standard.removeObject(forKey: permissionsKey)
        }
        if accessToken != nil, let permissions {
            savePermissions(permissions)
        }
        YouVersionPlatformLogger.debug("Auth storage: incoming permissions=\(permissions?.sorted().description ?? "<not supplied>"); cumulative stored permissions=\(storedPermissions); \(accessToken.map(YouVersionAPI.Users.tokenScopeSummary) ?? "access token absent")", category: "Auth")
        YouVersionAPI.Users.warnIfClientIDMismatch(accessToken, appKey: Self.appKey)
        if didChangeSession {
            authSessionGeneration += 1
            BibleHighlightsViewModel.shared.reset()
            NotificationCenter.default.post(name: BibleHighlightsViewModel.resetCustomInstancesNotification, object: nil)
            NotificationCenter.default.post(name: authStateDidChangeNotification, object: nil)
        }
        if previousAuthData?.accessToken != accessToken || previousAuthData?.idToken != idToken || previousPermissions != storedPermissions {
            NotificationCenter.default.post(name: authDataDidChangeNotification, object: nil)
        }
    }

    @MainActor
    public static func clearAuthTokens() {
        saveAuthData(accessToken: nil, refreshToken: nil, idToken: nil, expiryDate: nil)
    }

    public static var accessToken: String? {
        UserDefaults.standard.string(forKey: accessTokenKey)
    }

    public static var authData: SignInWithYouVersionResult? {
        guard let accessToken = UserDefaults.standard.string(forKey: accessTokenKey) else {
            return nil
        }

        let refreshToken = UserDefaults.standard.string(forKey: refreshTokenKey)
        let idToken = UserDefaults.standard.string(forKey: idTokenKey)
        let expiryDate = UserDefaults.standard.object(forKey: expiryDateKey) as? Date

        return SignInWithYouVersionResult(
            accessToken: accessToken,
            refreshToken: refreshToken,
            idToken: idToken,
            expiryDate: expiryDate,
            permissionValues: storedPermissions
        )
    }

    private static func savePermissions(_ permissions: [String]) {
        let rawValues = Set(storedPermissions + permissions)
            .sorted()
        UserDefaults.standard.set(rawValues, forKey: permissionsKey)
    }
    
    @available(*, deprecated, message: "Use hasPermission(_:) with a raw String permission value instead.")
    public static func hasPermission(_ permission: SignInWithYouVersionPermission) -> Bool {
        permissionEnums.contains(permission)
    }

    public static func hasPermission(_ permission: String) -> Bool {
        storedPermissions.contains(permission)
    }

}

/// Convenience function to configure YouVersionPlatform. Run just once, in your app's initialization code. For example:
/// "import YouVersionPlatform; YouVersionPlatform.configure(appKey: ...)"
@MainActor
public func configure(appKey: String) {
    YouVersionPlatformConfiguration.configure(appKey: appKey)
}
