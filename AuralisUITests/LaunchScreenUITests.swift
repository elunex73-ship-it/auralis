import XCTest

final class LaunchScreenUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The splash must be on screen at launch and must go away after startup.
    @MainActor
    func testSplashIsVisibleAtLaunchAndDisappearsAfterStartup() throws {
        let app = XCUIApplication()
        // Test-only hook: holds the first real step so the splash is easy to
        // observe on fast simulators. Production launches have no delay.
        app.launchEnvironment["AURALIS_UI_TEST_STARTUP_DELAY_MS"] = "1500"
        app.launch()

        let splash = app.otherElements["launch-splash"]
        XCTAssertTrue(splash.waitForExistence(timeout: 2), "Launch splash should be visible at launch")
        XCTAssertTrue(app.staticTexts["launch-status"].exists, "Status line should be visible on the splash")

        let mainUI = app.otherElements["main-ui"]
        XCTAssertTrue(mainUI.waitForExistence(timeout: 12), "Main UI should appear after startup completes")
        XCTAssertTrue(splash.waitForNonExistence(timeout: 2), "Launch splash should disappear after startup completes")
    }

    /// Cold-start measurement. Run this on a device or simulator with
    /// `xcodebuild test` and read the reported average launch time.
    @MainActor
    func testColdStartLaunchTime() throws {
        let app = XCUIApplication()
        let metric = XCTApplicationLaunchMetric()
        measure(metrics: [metric]) {
            app.launch()
            app.terminate()
        }
    }
}
