import XCTest

final class NavigationTests: XCTestCase {
  func testSystemTabsAndPickerRoundTrip() {
    let app = XCUIApplication()
    app.launch()
    let invest = app.tabBars.buttons["Investir"]
    XCTAssertTrue(invest.waitForExistence(timeout: 45))
    let tabs = app.tabBars.firstMatch
    XCTAssertEqual(tabs.buttons.count, 5)
    for name in ["Accueil", "Activité", "Investir", "Budget", "Plus"] {
      let button = tabs.buttons[name]
      XCTAssertTrue(tabs.frame.contains(CGPoint(x: button.frame.midX, y: button.frame.midY)))
    }
    let attachment = XCTAttachment(data: app.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
    attachment.name = "system-tab-bar-dark.png"
    attachment.lifetime = .keepAlways
    add(attachment)
    for _ in 0..<4 { app.swipeUp() }
    let finalRow = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Position 19")).firstMatch
    XCTAssertTrue(finalRow.waitForExistence(timeout: 8))
    XCTAssertLessThan(finalRow.frame.maxY, tabs.buttons["Investir"].frame.minY)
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
    for name in ["Activité", "Budget", "Plus"] {
      tabs.buttons[name].tap()
      let destination = app.descendants(matching: .any)
        .matching(NSPredicate(format: "label == %@", "Section " + name)).firstMatch
      XCTAssertTrue(destination.waitForExistence(timeout: 8), name)
    }
    app.tabBars.buttons["Accueil"].tap()
    for _ in 0..<4 { app.swipeDown() }
    XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Portefeuille démo")).firstMatch.waitForExistence(timeout: 8))
    tabs.buttons["Plus"].tap()
    let prepare = app.buttons["Préparer le cache de test"]
    XCTAssertTrue(prepare.waitForExistence(timeout: 8))
    prepare.tap()
    let prepared = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label == %@", "Cache de test préparé")).firstMatch
    XCTAssertTrue(prepared.waitForExistence(timeout: 12))
    app.terminate()
    app.launch()
    let restored = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label == %@", "Cache isolé après redémarrage")).firstMatch
    XCTAssertTrue(restored.waitForExistence(timeout: 20))
  }
}
