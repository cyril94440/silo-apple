import XCTest

@MainActor final class LabUI: XCTestCase {
    let remote = XCUIRemote.shared
    func capture(_ name:String) {
        Thread.sleep(forTimeInterval: 0.9)
        let snap = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        snap.name = "proof-" + name
        snap.lifetime = .keepAlways
        add(snap)
    }
    func press(_ direction: XCUIRemote.Button, _ n:Int=1) {
        for _ in 0..<n { remote.press(direction) }
    }
    func start(_ mode:String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lab", mode, "-perfHitchLog", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25))
        Thread.sleep(forTimeInterval: 2)
        return app
    }
    func testRows() {
        let app = start("-labRows")
        capture("01-start")
        press(.right,3); capture("02-resume")
        press(.right,10); capture("03-resume-far")
        press(.left,10); capture("04-resume-return")
        press(.down); capture("05-next")
        press(.right,10); capture("06-next-far")
        press(.left,8); capture("07-next-return")
        press(.down); capture("08-posters")
        press(.right,12); capture("09-posters-far")
        press(.left,9); capture("10-posters-return")
        press(.down,4); capture("11-down")
        press(.up,6); capture("12-up")
        remote.press(.select, forDuration:1.1); capture("13-menu")
        press(.menu); capture("14-dismiss")
        XCTAssertEqual(app.state,.runningForeground)
    }
    func testGrid() {
        let app = start("-labGrid")
        capture("21-grid")
        press(.right,4); capture("22-grid-right")
        press(.down,8); capture("23-grid-down")
        press(.left,3); capture("24-grid-left")
        press(.up,8); capture("25-grid-up")
        XCTAssertEqual(app.state,.runningForeground)
    }
}
