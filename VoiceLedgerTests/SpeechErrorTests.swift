import XCTest
@testable import VoiceLedger

final class SpeechErrorTests: XCTestCase {
    private func message(_ error: Error) -> String {
        SpeechError.localized(error).localizedDescription
    }

    func testEnglishNoSpeechBecomesChinese() {
        let error = NSError(
            domain: "kAFASRErrorDomain",
            code: 203,
            userInfo: [NSLocalizedDescriptionKey: "no speech detected"]
        )

        let text = message(error)

        XCTAssertEqual(text, "没有识别到语音内容，请靠近麦克风重新说一遍")
        XCTAssertFalse(text.lowercased().contains("no speech"))
    }

    func testNoUtteranceMapsToNoSpeech() {
        let error = NSError(
            domain: NSPOSIXErrorDomain,
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "No utterance recognized"]
        )

        XCTAssertEqual(message(error), "没有识别到语音内容，请靠近麦克风重新说一遍")
    }

    func testTimeoutMapsToTimeoutMessage() {
        let error = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorTimedOut,
            userInfo: [NSLocalizedDescriptionKey: "The request timed out."]
        )

        XCTAssertEqual(message(error), "语音识别超时，请重试")
    }

    func testAuthorizationErrorMapsToPermissionMessage() {
        let error = NSError(
            domain: "kAFASRErrorDomain",
            code: 1101,
            userInfo: [NSLocalizedDescriptionKey: "Request not authorized"]
        )

        XCTAssertEqual(message(error), "未获得语音识别权限，请前往系统设置授权")
    }

    func testUnavailableDomainCodeWithoutDescriptionMapsToUnavailable() {
        let error = NSError(domain: "kAFASRErrorDomain", code: 1102, userInfo: [:])

        XCTAssertEqual(message(error), "当前语音识别服务不可用，请稍后重试")
    }

    func testUnknownErrorKeepsChinesePrefix() {
        let error = NSError(
            domain: "custom",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Something odd happened"]
        )

        let text = message(error)

        XCTAssertTrue(text.hasPrefix("语音识别失败："))
        XCTAssertTrue(text.contains("Something odd happened"))
    }

    func testAlreadyLocalizedSpeechErrorIsUntouched() {
        XCTAssertEqual(message(SpeechError.noSpeech), "没有识别到语音内容，请靠近麦克风重新说一遍")
    }
}
