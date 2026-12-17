import XCTest
@testable import Auralis

final class TimeFormatTests: XCTestCase {
    func testClockString() {
        XCTAssertEqual(TimeFormat.string(from: 0), "0:00")
        XCTAssertEqual(TimeFormat.string(from: -12), "0:00")
        XCTAssertEqual(TimeFormat.string(from: 67), "1:07")
        XCTAssertEqual(TimeFormat.string(from: 856), "14:16")
        XCTAssertEqual(TimeFormat.string(from: 3727), "1:02:07")
        XCTAssertEqual(TimeFormat.string(from: .infinity), "0:00")
    }

    func testSpokenString() {
        XCTAssertEqual(TimeFormat.spoken(from: 0), "0 seconds")
        XCTAssertEqual(TimeFormat.spoken(from: 1), "1 second")
        XCTAssertEqual(TimeFormat.spoken(from: 62), "1 minute 2 seconds")
        XCTAssertEqual(TimeFormat.spoken(from: 3600), "1 hour")
        XCTAssertEqual(TimeFormat.spoken(from: 3725), "1 hour 2 minutes 5 seconds")
    }

    func testCollectionDuration() {
        XCTAssertEqual(TimeFormat.totalDuration(0), "0 min")
        XCTAssertEqual(TimeFormat.totalDuration(30), "1 min")
        XCTAssertEqual(TimeFormat.totalDuration(90), "2 min")
        XCTAssertEqual(TimeFormat.totalDuration(3600), "1 hr")
        XCTAssertEqual(TimeFormat.totalDuration(4500), "1 hr 15 min")
    }

    func testCompactCount() {
        XCTAssertEqual(TimeFormat.compactCount(0), "0")
        XCTAssertEqual(TimeFormat.compactCount(999), "999")
        XCTAssertEqual(TimeFormat.compactCount(1000), "1K")
        XCTAssertEqual(TimeFormat.compactCount(1227), "1.2K")
        XCTAssertEqual(TimeFormat.compactCount(1_000_000), "1M")
        XCTAssertEqual(TimeFormat.compactCount(1_500_000), "1.5M")
    }
}
