import XCTest

@MainActor final class LabUI: XCTestCase {
    let remote = XCUIRemote.shared
    func capture(_ name: String) {
        Thread.sleep(forTimeInterval: 1.5)
        let snap = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        snap.name = "proof-" + name
        snap.lifetime = .keepAlways
        add(snap)
    }
    func press(_ direction: XCUIRemote.Button, _ n: Int = 1) {
        for _ in 0..<n { remote.press(direction) }
    }
    private func launch(_ app: XCUIApplication) {
        let run = UUID().uuidString
        app.launchEnvironment["SILO_LAB_RUN"] = run
        XCTContext.runActivity(named: "Lab result lab-\(run).json") { _ in
            app.launch()
        }
    }

    func start(_ mode: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lab", mode, "-perfHitchLog", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        launch(app)
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25))
        Thread.sleep(forTimeInterval: 2)
        return app
    }
    func testSweep() {
        let app = start("-labRows")
        for _ in 0..<2 {
            press(.right, 12)
            press(.left, 12)
        }
        press(.down)
        for _ in 0..<2 {
            press(.right, 12)
            press(.left, 12)
        }
        press(.down)
        for _ in 0..<2 {
            press(.right, 12)
            press(.left, 12)
        }
        Thread.sleep(forTimeInterval: 1.4)
        XCTAssertEqual(app.state, .runningForeground)
    }
    func testRows() {
        let app = start("-labRows")
        capture("01-start")
        press(.right, 3)
        capture("02-resume")
        press(.right, 10)
        capture("03-resume-far")
        press(.left, 10)
        capture("04-resume-return")
        press(.down)
        capture("05-next")
        press(.right, 10)
        capture("06-next-far")
        press(.left, 8)
        capture("07-next-return")
        press(.down)
        capture("08-posters")
        press(.right, 12)
        capture("09-posters-far")
        press(.left, 9)
        capture("10-posters-return")
        press(.down, 4)
        capture("11-down")
        press(.up, 6)
        capture("12-up")
        remote.press(.select, forDuration: 1.1)
        capture("13-menu")
        press(.menu)
        capture("14-dismiss")
        XCTAssertEqual(app.state, .runningForeground)
    }
    func testGrid() {
        let app = start("-labGrid")
        capture("21-grid")
        press(.right, 4)
        capture("22-grid-right")
        press(.down, 8)
        capture("23-grid-down")
        press(.left, 3)
        capture("24-grid-left")
        press(.up, 8)
        capture("25-grid-up")
        XCTAssertEqual(app.state, .runningForeground)
    }

    func driveMutation(_ mode: String) {
        let app = start(mode)
        func verify(_ step: Int, _ id: Int) {
            remote.press(.select)
            let label = "Action \(step) on id-\(id)"
            let wanted = app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
            XCTAssertTrue(wanted.waitForExistence(timeout: 3), "Missing \(label)")
            capture("\(30+step)-step")
        }
        press(.right, 2)
        capture("30-ready")
        verify(1, 2)
        verify(2, 2)
        verify(3, 2)
        verify(4, 3)
        verify(5, 3)
        verify(6, 9)
        press(.right, 3)
        capture("37-explore")
        press(.select)
        XCTAssertTrue(
            app.staticTexts["Explore 6"].waitForExistence(timeout: 3)
                || app.staticTexts.matching(NSPredicate(format: "label == 'Explore 6'")).firstMatch.exists)
        capture("38-explored")
        press(.left, 2)
        capture("39-back")
        remote.press(.select, forDuration: 1.15)
        capture("40-menu")
        press(.menu)
        capture("41-dismiss")
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testMutation() { driveMutation("-labMutation") }
    func testThumbMutation() { driveMutation("-labThumbMutation") }

    func testLong() {
        let app = start("-labRows")
        capture("51-start")
        press(.right, 20)
        capture("52-explore-top")
        press(.left)
        capture("53-last-card")
        for i in 1...9 {
            press(.down)
            Thread.sleep(forTimeInterval: 0.60)
            if i % 3 == 0 { capture("5\(3+i/3)-row-\(i)") }
        }
        press(.right, 20)
        capture("57-explore-lower")
        press(.left, 10)
        capture("58-middle")
        for _ in 1...9 {
            press(.up)
            Thread.sleep(forTimeInterval: 0.6)
        }
        capture("59-return")
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testCollections() {
        let app = start("-labCollections")
        capture("71-start")
        for _ in 0..<2 {
            press(.right, 12)
            press(.left, 12)
        }
        capture("72-return")
        press(.right, 8)
        capture("73-middle")
        press(.down)
        capture("74-next")
        press(.up)
        capture("75-back")
        XCTAssertEqual(app.state, .runningForeground)
    }
    func testMenuActions() {
        for (idx, mode) in ["-labMutation", "-labThumbMutation"].enumerated() {
            let app = start(mode)
            press(.right, 2)
            Thread.sleep(forTimeInterval: 0.9)
            press(.select)
            let label = app.staticTexts.matching(NSPredicate(format: "label == 'Action 1 on id-2'")).firstMatch
            XCTAssertTrue(label.waitForExistence(timeout: 3))
            remote.press(.select, forDuration: 1.2)
            capture("\(80+idx*5)-menu")
            press(.select)
            let watched = app.staticTexts.matching(NSPredicate(format: "label == 'Watched id-2 true'")).firstMatch
            XCTAssertTrue(watched.waitForExistence(timeout: 4))
            capture("\(81+idx*5)-watched")
            press(.select)
            XCTAssertTrue(
                app.staticTexts.matching(NSPredicate(format: "label == 'Action 2 on id-2'")).firstMatch
                    .waitForExistence(timeout: 4))
            capture("\(82+idx*5)-resume")
            app.terminate()
        }
    }
    func testFrench() {
        let app = XCUIApplication()
        app.launchArguments = ["-lab", "-labRows", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        launch(app)
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25))
        Thread.sleep(forTimeInterval: 2)
        capture("91-fr-start")
        press(.right, 2)
        capture("92-fr-resume")
        press(.down)
        capture("93-fr-next")
        press(.right, 4)
        capture("94-fr-episode")
        remote.press(.select, forDuration: 1.2)
        capture("95-fr-menu")
        press(.menu)
        capture("96-fr-dismiss")
        press(.down)
        capture("97-fr-poster")
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testScope() {
        let app = start("-labScope")
        press(.right, 2)
        capture("61-before")
        for (index, suffix) in ["movie", "series", "none"].enumerated() {
            press(.select)
            let wanted = app.staticTexts.matching(NSPredicate(format: "label == %@", "collection-2 " + suffix))
                .firstMatch
            XCTAssertTrue(wanted.waitForExistence(timeout: 3), "Expected " + suffix)
            capture("\(62+index)-" + suffix)
        }
    }

    func testSteady() {
        let app = start("-labRows")
        func paced(_ dir: XCUIRemote.Button, _ count: Int) {
            for _ in 0..<count {
                press(dir)
                Thread.sleep(forTimeInterval: 0.28)
            }
        }
        capture("01-start")
        paced(.right, 3)
        capture("02-resume")
        paced(.right, 10)
        capture("03-resume-far")
        paced(.left, 10)
        capture("04-resume-return")
        press(.down)
        capture("05-next")
        paced(.right, 10)
        capture("06-next-far")
        paced(.left, 8)
        capture("07-next-return")
        press(.down)
        capture("08-posters")
        paced(.right, 12)
        capture("09-posters-far")
        paced(.left, 9)
        capture("10-posters-return")
        for _ in 0..<4 {
            press(.down)
            Thread.sleep(forTimeInterval: 0.7)
        }
        capture("11-down")
        for _ in 0..<6 {
            press(.up)
            Thread.sleep(forTimeInterval: 0.7)
        }
        capture("12-up")
        remote.press(.select, forDuration: 1.1)
        capture("13-menu")
        press(.menu)
        capture("14-dismiss")
        XCTAssertEqual(app.state, .runningForeground)
    }

    private func route(_ scenario: String, _ steps: String, pause: Double) {
        let app = start("-lab" + scenario)
        var shot = 0
        for step in steps {
            guard app.state == .runningForeground else {
                XCTFail("The fixture left the foreground")
                return
            }
            switch step {
            case "*":
                shot += 1
                capture(scenario + "-" + String(format: "%02d", shot))
            case " ": Thread.sleep(forTimeInterval: 0.65)
            case "R": press(.right)
            case "L": press(.left)
            case "D": press(.down)
            case "U": press(.up)
            case "X": press(.select)
            case "P": press(.playPause)
            default: XCTFail("Unknown command")
            }
            Thread.sleep(forTimeInterval: pause)
        }
        Thread.sleep(forTimeInterval: 1.4)
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testFastRow() {
        route("Rows", String(repeating: "RRRRRRRRRRRRRRLLLLLLLLLLLLLL", count: 2), pause: 0)
    }

    func testFastVertical() {
        route("Rows", String(repeating: "DDDDDDDDDDUUUUUUUUUU", count: 2), pause: 0.13)
    }

    func testEpisodes() {
        route("Episodes", "*RRRRRRRR*LLLL*X*R*P*", pause: 0.12)
    }

    func testDiscovery() {
        route("Discovery", "DDDDDDDDDD RRRRRRRRRRRRRRLLLLLLLLLLLLLL UUUUUUUUUU", pause: 0.08)
    }

    func testRefresh() {
        route("Discovery", "*RRRR*D*RR*P *R*P *R*P *L*D*U*", pause: 0.25)
    }

    func testPanes() {
        let playback = String(repeating: "D", count: 20) + String(repeating: "U", count: 20)
        let subtitles = String(repeating: "D", count: 24) + String(repeating: "U", count: 24)
        route("Settings", "DDR *" + playback + "* LDR *" + subtitles + "* LUUU*", pause: 0.15)
    }
}
