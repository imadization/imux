import Testing
@testable import ImuxCore

@Suite("Run context")
struct RunContextTests {
    @Test func xcodePreviewsAreRecognised() {
        #expect(RunContext.isPreview(["XCODE_RUNNING_FOR_PREVIEWS": "1"]))
    }

    @Test func anythingElseIsTheRealApp() {
        #expect(!RunContext.isPreview([:]))
        #expect(!RunContext.isPreview(["XCODE_RUNNING_FOR_PREVIEWS": "0"]))
        #expect(!RunContext.isPreview(["XCODE_RUNNING_FOR_PREVIEWS": ""]))
    }
}
