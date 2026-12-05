import XCTest

final class NavigationTests: XCTestCase {
  func testSystemTabsAndPickerRoundTrip() {
    let app = XCUIApplication()
    app.launch()
    let invest = app.tabBars.buttons["Investir"]
    XCTAssertTrue(invest.waitForExistence(timeout: 45))
    invest.tap()
    let picker = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Ensemble")).firstMatch
    XCTAssertTrue(picker.waitForExistence(timeout: 8))
    picker.tap()
    let crypto = app.tables.staticTexts["Crypto"]
    XCTAssertTrue(crypto.waitForExistence(timeout: 8))
    crypto.tap()
    let updated = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Crypto")).firstMatch
    XCTAssertTrue(updated.waitForExistence(timeout: 8))
    updated.tap()
    let cancel = app.navigationBars.buttons.firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 8))
    cancel.tap()
    XCTAssertTrue(updated.waitForExistence(timeout: 8))
    app.tabBars.buttons["Accueil"].tap()
    XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Portefeuille démo")).firstMatch.waitForExistence(timeout: 8))
  }
}
