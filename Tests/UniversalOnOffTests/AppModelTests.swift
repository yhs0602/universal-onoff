import XCTest
@testable import UniversalOnOff

@MainActor
private final class FakeSettings: UniversalControlSettingsAccess {
    var value = true
    var failure = false
    var writes: [Bool] = []
    func readEnabled() throws -> Bool {
        if failure { throw SettingsFailure(message: "API unavailable") }
        return value
    }
    func writeEnabled(_ enabled: Bool) throws { writes.append(enabled); value = enabled }
}

final class AppModelTests: XCTestCase {
    @MainActor func testToggleUsesExternalChangeInsteadOfStaleIcon() async {
        let settings = FakeSettings()
        let model = AppModel(settings: settings)
        XCTAssertEqual(model.enabled, true)
        settings.value = false
        model.toggle()
        model.toggle() // Duplicate click while applying must not toggle again.
        XCTAssertEqual(settings.writes, [true])
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertEqual(model.enabled, true)
        XCTAssertFalse(model.busy)
    }

    @MainActor func testUnavailableAPINeverWritesAndDoesNotShowFalseOff() {
        let settings = FakeSettings()
        settings.failure = true
        let model = AppModel(settings: settings)
        XCTAssertNil(model.enabled)
        model.toggle()
        XCTAssertTrue(settings.writes.isEmpty)
        XCTAssertNil(model.enabled)
        XCTAssertEqual(model.message, "API unavailable")
    }

    @MainActor func testExternalChangesAreReflectedByRefresh() {
        let settings = FakeSettings()
        let model = AppModel(settings: settings)
        settings.value = false
        model.refresh()
        XCTAssertEqual(model.enabled, false)
        XCTAssertTrue(settings.writes.isEmpty)
    }
}
