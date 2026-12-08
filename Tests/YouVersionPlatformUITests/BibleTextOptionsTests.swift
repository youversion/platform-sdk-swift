import SwiftUI
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformUI

@MainActor
@Suite struct BibleTextOptionsTests {
    private struct ThemeProvider: ReaderThemeProviding {
        let colorTheme: ReaderTheme?
    }

    private static let lightRed = "#94000C"
    private static let darkRed = "#E4BFC2"

    private func hex(_ color: Color, in colorScheme: ColorScheme = .light) -> String {
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        let resolved = color.resolve(in: environment)
        return String(
            format: "#%02X%02X%02X",
            Int((resolved.red * 255).rounded()),
            Int((resolved.green * 255).rounded()),
            Int((resolved.blue * 255).rounded())
        )
    }

    @Test(arguments: ReaderTheme.allThemes, [ColorScheme.light, .dark])
    func readerWordsOfChristColorFollowsReaderThemeNotAppearance(theme: ReaderTheme, appearance: ColorScheme) {
        let expected = theme.colorScheme == .dark ? Self.darkRed : Self.lightRed
        #expect(hex(ThemeProvider(colorTheme: theme).readerWordsOfChristColor, in: appearance) == expected)
    }

    @Test func readerWordsOfChristColorWithoutThemeIsLight() {
        #expect(hex(ThemeProvider(colorTheme: nil).readerWordsOfChristColor, in: .dark) == Self.lightRed)
    }

    @Test func defaultWordsOfChristColorFollowsAppearance() {
        let options = BibleTextOptions()
        #expect(hex(options.wordsOfChristColor, in: .light) == Self.lightRed)
        #expect(hex(options.wordsOfChristColor, in: .dark) == Self.darkRed)
    }

    @available(*, deprecated)
    @Test func deprecatedInitializerDefaultFollowsAppearance() {
        let options = BibleTextOptions(verseNumColor: .gray)
        #expect(hex(options.wocColor, in: .light) == Self.lightRed)
        #expect(hex(options.wocColor, in: .dark) == Self.darkRed)
    }

    @Test func standaloneWordsOfChristFollowAppearanceWhileMounted() throws {
        let renderer = ImageRenderer(content: AppearanceHost(colorScheme: .light))
        renderer.scale = 1

        #expect(try pixelCount(of: Self.lightRed, in: renderer) > 100)
        #expect(try pixelCount(of: Self.darkRed, in: renderer) == 0)

        renderer.content = AppearanceHost(colorScheme: .dark)

        #expect(try pixelCount(of: Self.darkRed, in: renderer) > 100)
        #expect(try pixelCount(of: Self.lightRed, in: renderer) == 0)
    }

    private func pixelCount(of hexColor: String, in renderer: ImageRenderer<AppearanceHost>) throws -> Int {
        let image = try #require(renderer.cgImage)
        let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try #require(CGContext(
            data: &pixels,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: image.width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let target = try #require(Color.rgbValue(fromHex: hexColor))
        var count = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let red = UInt32(pixels[index]) << 16
            let green = UInt32(pixels[index + 1]) << 8
            let blue = UInt32(pixels[index + 2])
            if red | green | blue == target {
                count += 1
            }
        }
        return count
    }
}

private struct AppearanceHost: View {
    let colorScheme: ColorScheme

    var body: some View {
        BibleTextView(
            html: #"<div><div class="p"><span class="yv-v" v="6"></span><span class="wj">I am the way</span></div></div>"#,
            reference: BibleReference(versionId: 1, bookId: "JHN", chapter: 14),
            textOptions: BibleTextOptions(fontSize: 64)
        )
        .frame(width: 600)
        .environment(\.colorScheme, colorScheme)
    }
}
