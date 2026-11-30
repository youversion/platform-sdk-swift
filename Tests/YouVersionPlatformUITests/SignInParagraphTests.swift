import Testing
@testable import YouVersionPlatformUI

@Suite struct SignInParagraphTests {
    @Test func replacesLeadingAppNameToken() {
        let paragraph = SignInWithYouVersionView.paragraph(
            template: "{{appName}} wants to connect to your YouVersion Bible App account.",
            appName: "My Church App"
        )

        #expect(paragraph == "My Church App wants to connect to your YouVersion Bible App account.")
        #expect(!paragraph.contains("{{appName}}"))
    }

    @Test func keepsPercentSignInAppNameVerbatim() {
        let paragraph = SignInWithYouVersionView.paragraph(
            template: "{{appName}} wants to connect.",
            appName: "100% Grace"
        )

        #expect(paragraph == "100% Grace wants to connect.")
    }

    @Test func keepsFormatSpecifiersInAppNameVerbatim() {
        let paragraph = SignInWithYouVersionView.paragraph(
            template: "{{appName}} wants to connect.",
            appName: "%@ %d %%"
        )

        #expect(paragraph == "%@ %d %% wants to connect.")
    }

    @Test func replacesAppNameTokenInMiddleOfTemplate() {
        let paragraph = SignInWithYouVersionView.paragraph(
            template: "Allow {{appName}} to connect to your account?",
            appName: "My Church App"
        )

        #expect(paragraph == "Allow My Church App to connect to your account?")
    }

    @Test func replacesAppNameTokenAtEndOfTemplate() {
        let paragraph = SignInWithYouVersionView.paragraph(
            template: "Connect your account to {{appName}}",
            appName: "My Church App"
        )

        #expect(paragraph == "Connect your account to My Church App")
    }

    @Test func leavesTemplateWithoutTokenUnchanged() {
        let template = "Would you like to proceed?"

        #expect(SignInWithYouVersionView.paragraph(template: template, appName: "My Church App") == template)
    }
}
