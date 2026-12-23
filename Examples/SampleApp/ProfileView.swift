import SwiftUI
import YouVersionPlatform

struct ProfileView: View {
#if !os(tvOS)
    @State private var contextProvider = ContextProvider()
#endif
    @State private var profile: Profile?
    @State private var dataExchangeStatusText: String?

    private struct Profile {
        let name = YouVersionAPI.Users.currentUserName ?? String(localized: "profile.no_name")
        let email = YouVersionAPI.Users.currentUserEmail ?? String(localized: "profile.no_email")
        let avatarURL = YouVersionAPI.Users.currentUserProfilePicture.flatMap { URL(string: $0) }
        let permissions: [String]
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    if let profile {
                        accountDetails(profile)
                    } else {
                        signInPrompt
                            .frame(minHeight: geometry.size.height)
                    }
                }
            }
            .navigationTitle("tab.profile")
        }
        .onAppear(perform: refreshProfile)
        .onReceive(NotificationCenter.default.publisher(for: YouVersionPlatformConfiguration.authStateDidChangeNotification)) { _ in
            dataExchangeStatusText = nil
            refreshProfile()
        }
    }

    private var signInPrompt: some View {
        VStack(spacing: 16) {
            profileIcon
                .frame(width: 96, height: 96)
            VStack(spacing: 6) {
                Text("Your profile")
                    .font(.title2.bold())
                Text("Sign in with your YouVersion account to see your profile here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 240)
            }
            SignInWithYouVersionButton(isStroked: false, onTap: doSignIn)
                .frame(maxWidth: .infinity)
                .background {
                    Capsule()
                        .fill(Color(.systemBackground))
                        .onTapGesture(perform: doSignIn)
                        .accessibilityHidden(true)
                }
                .overlay(Capsule().strokeBorder(.quaternary))
                .accessibilityRepresentation {
                    Button(String.localized("signIn.button.accessibility"), action: doSignIn)
                }
        }
        .multilineTextAlignment(.center)
        .padding(32)
    }

    private var profileIcon: some View {
        Image(systemName: "person")
            .resizable()
            .scaledToFit()
            .scaleEffect(0.42)
            .background(Color(.secondarySystemBackground), in: Circle())
            .accessibilityHidden(true)
    }

    private func accountDetails(_ profile: Profile) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                AsyncImage(url: profile.avatarURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    profileIcon
                }
                .frame(width: 64, height: 64)
                .clipShape(Circle())
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name)
                        .font(.title3.weight(.semibold))
                    Text(profile.email)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Granted permissions")
                    .font(.headline)
                ForEach(profile.permissions, id: \.self) { permission in
                    Label(permissionLabel(permission), systemImage: "checkmark.circle")
                }
                if !profile.permissions.contains("highlights") {
                    Button("profile.request_highlights_permission", action: requestHighlightsPermission)
                }
                if let dataExchangeStatusText {
                    Text(dataExchangeStatusText)
                        .font(.footnote)
                }
            }
            .padding(.horizontal, 8)

            Button(action: YouVersionAPI.Users.signOut) {
                Text("profile.sign_out")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .overlay(Capsule().strokeBorder(.quaternary))
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
    }

    private func permissionLabel(_ permission: String) -> String {
        if permission == "openid" {
            return "OpenID"
        }
        let words = permission.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    private func refreshProfile() {
        profile = YouVersionPlatformConfiguration.authData.map { Profile(permissions: $0.permissionValues) }
    }

    private func doSignIn() {
        Task {
            do {
#if os(tvOS)
                _ = try await YouVersionAPI.Users.signIn(permissions: ["profile", "email"])
#else
                _ = try await YouVersionAPI.Users.signIn(
                    permissions: ["profile", "email"],
                    contextProvider: contextProvider
                )
#endif
                // The user is signed in! Their accessToken will automatically be saved
                // to UserDefaults on this device, so they don't have to log in again next time.
                // Now you may use accessors like YouVersionAPI.Users.currentUserName.
            } catch {
                print("Sign In failed: \(error.localizedDescription)")
            }
        }
    }
    
    private func requestHighlightsPermission() {
        dataExchangeStatusText = nil
        Task {
            do {
#if os(tvOS)
                let session = DataExchangeSession()
#else
                let session = DataExchangeSession(contextProvider: contextProvider)
#endif
                _ = try await session.requestDataExchange(permissions: ["highlights"])
                refreshProfile()
            } catch {
                dataExchangeStatusText = String(
                    format: String(localized: "profile.highlights_permission_failed"),
                    error.localizedDescription
                )
            }
        }
    }

}

#Preview {
    ProfileView()
}
