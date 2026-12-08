import XCTest
@testable import ComfyColabCore

final class WebViewPolicyTests: XCTestCase {
    func testBlobAndAttachmentDownloadPolicyAndUniqueDestination() {
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: true, scheme: "blob"))
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "blob"))
        XCTAssertFalse(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "http"))

        let dir = URL(fileURLWithPath: "/Users/test/Downloads")
        let taken: Set<String> = ["/Users/test/Downloads/output.png", "/Users/test/Downloads/output_1.png"]
        let resolved = WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "output.png") { taken.contains($0.path) }
        XCTAssertEqual(resolved.lastPathComponent, "output_2.png")
    }

    func testNavigationPolicyAllowsLoopbackAndOpensExternalHTTPExternally() {
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "http://127.0.0.1:8188/"),
                shouldPerformDownload: false
            ),
            .allow
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "http://localhost:8188/api/view?filename=out.png"),
                shouldPerformDownload: false
            ),
            .allow
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "http://[::1]:8188/"),
                shouldPerformDownload: false
            ),
            .allow
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "about:blank"),
                shouldPerformDownload: false
            ),
            .allow
        )

        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "https://github.com/comfyanonymous/ComfyUI"),
                shouldPerformDownload: false
            ),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "http://docs.comfy.org/"),
                shouldPerformDownload: false
            ),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "https://localhost.attacker.example/phish"),
                shouldPerformDownload: false
            ),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "https://127.0.0.1.evil.example/"),
                shouldPerformDownload: false
            ),
            .openExternally
        )

        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "blob:http://127.0.0.1:8188/1234-5678"),
                shouldPerformDownload: false
            ),
            .download
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "data:application/json;charset=utf-8,%7B%7D"),
                shouldPerformDownload: false
            ),
            .download
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "http://127.0.0.1:8188/view?filename=workflow.json"),
                shouldPerformDownload: true
            ),
            .download
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "file:///Users/test/workflow.json"),
                shouldPerformDownload: false
            ),
            .cancel
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: nil,
                shouldPerformDownload: false
            ),
            .cancel
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "javascript:alert(1)"),
                shouldPerformDownload: false
            ),
            .cancel
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "mailto:support@example.com"),
                shouldPerformDownload: false
            ),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "https://github.com/comfyanonymous/ComfyUI"),
                shouldPerformDownload: false,
                isMainFrame: false,
                isLinkActivated: true
            ),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: URL(string: "https://example.com/embed"),
                shouldPerformDownload: false,
                isMainFrame: false,
                isLinkActivated: false
            ),
            .allow
        )
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "BLOB"))
        XCTAssertTrue(WebViewNavigationHelper.shouldDownload(shouldPerformDownload: false, scheme: "DATA"))
    }

    func testDownloadResponsePolicyForAttachmentAndUnsupportedMIMETypes() {
        XCTAssertTrue(
            WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: true,
                contentDisposition: "attachment; filename=\"workflow.json\""
            )
        )
        XCTAssertTrue(
            WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: true,
                contentDisposition: "ATTACHMENT"
            )
        )
        XCTAssertFalse(
            WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: true,
                contentDisposition: "inline; filename=\"preview.png\""
            )
        )
        XCTAssertTrue(
            WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: false,
                contentDisposition: nil,
                isForMainFrame: true
            )
        )
        XCTAssertFalse(
            WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: false,
                contentDisposition: nil,
                isForMainFrame: false
            )
        )
    }

    func testFilenameSanitizationAndSequentialCollisionSuffixing() {
        let dir = URL(fileURLWithPath: "/Users/test/Downloads")

        // Empty, whitespace, dot-only, and traversal inputs sanitize safely inside Downloads.
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "") { _ in false }.path,
            "/Users/test/Downloads/download"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "   \n\t  ") { _ in false }.path,
            "/Users/test/Downloads/download"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "../../etc/passwd") { _ in false }.path,
            "/Users/test/Downloads/passwd"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "../../..") { _ in false }.path,
            "/Users/test/Downloads/download"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "..") { _ in false }.path,
            "/Users/test/Downloads/download"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: ".hidden_workflow.json") { _ in false }.lastPathComponent,
            "hidden_workflow.json"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "bad:name\0file.json") { _ in false }.lastPathComponent,
            "bad_name_file.json"
        )

        // Sequential collision checks for extensionless and extensioned files.
        let takenExtensionless: Set<String> = [
            "/Users/test/Downloads/workflow",
            "/Users/test/Downloads/workflow_1"
        ]
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "workflow") { takenExtensionless.contains($0.path) }.lastPathComponent,
            "workflow_2"
        )

        let takenFirstOnly: Set<String> = ["/Users/test/Downloads/render.mp4"]
        XCTAssertEqual(
            WebViewNavigationHelper.uniqueDestinationURL(in: dir, suggestedFilename: "render.mp4") { takenFirstOnly.contains($0.path) }.lastPathComponent,
            "render_1.mp4"
        )

        // Content-Disposition filename extraction + MIME fallback.
        XCTAssertEqual(
            WebViewNavigationHelper.preferredDownloadFilename(
                suggestedFilename: "Unknown",
                mimeType: "application/json",
                contentDisposition: "attachment; filename=\"my_workflow.json\""
            ),
            "my_workflow.json"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.preferredDownloadFilename(
                suggestedFilename: "",
                mimeType: "image/png",
                contentDisposition: nil
            ),
            "comfyui-image.png"
        )
        XCTAssertEqual(
            WebViewNavigationHelper.preferredDownloadFilename(
                suggestedFilename: "fallback.json",
                mimeType: "application/json",
                contentDisposition: "attachment; filename=\"legacy.json\"; filename*=UTF-8''my%20workflow%20v2.json"
            ),
            "my workflow v2.json"
        )
    }

    func testComfyReelURLResolutionAndNavigationPolicy() {
        let baseURL = URL(string: "http://127.0.0.1:8188")!
        let reelURL = WebViewNavigationHelper.comfyReelURL(from: baseURL)
        XCTAssertEqual(reelURL.absoluteString, "http://127.0.0.1:8188/comfyreel/")

        let dirtyBaseURL = URL(string: "http://localhost:8189/?view=workflows#top")!
        let cleanedReelURL = WebViewNavigationHelper.comfyReelURL(from: dirtyBaseURL)
        XCTAssertEqual(cleanedReelURL.absoluteString, "http://localhost:8189/comfyreel/")

        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(for: reelURL, shouldPerformDownload: false),
            .allow
        )
    }

    func testTailscaleHostValidationAndAllowedHostNavigationPolicy() {
        XCTAssertTrue(WebViewNavigationHelper.isTailscaleHost("colab-comfy.tail1234.ts.net"))
        XCTAssertTrue(WebViewNavigationHelper.isTailscaleHost("100.64.0.1"))
        XCTAssertTrue(WebViewNavigationHelper.isTailscaleHost("100.127.255.254"))

        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost("ts.net"))
        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost(".ts.net"))
        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost("evil.ts.net.attacker.com"))
        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost("100.63.255.255"))
        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost("100.128.0.1"))
        XCTAssertFalse(WebViewNavigationHelper.isTailscaleHost("192.168.1.10"))

        let tsRoot = URL(string: "https://colab-comfy.tail1234.ts.net/")!
        let tsReel = URL(string: "https://colab-comfy.tail1234.ts.net/comfyreel/")!
        let unrelated = URL(string: "https://other.tail9999.ts.net/")!

        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(for: tsRoot, shouldPerformDownload: false),
            .openExternally
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: tsRoot,
                shouldPerformDownload: false,
                allowedHost: "colab-comfy.tail1234.ts.net"
            ),
            .allow
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: tsReel,
                shouldPerformDownload: false,
                allowedHost: "COLAB-COMFY.tail1234.ts.net"
            ),
            .allow
        )
        XCTAssertEqual(
            WebViewNavigationHelper.navigationDecision(
                for: unrelated,
                shouldPerformDownload: false,
                allowedHost: "colab-comfy.tail1234.ts.net"
            ),
            .openExternally
        )
    }
}
