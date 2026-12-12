//
//  chafenqiUITests.swift
//  chafenqiUITests
//
//  Created by 刘易斯 on 2023/1/6.
//

import XCTest

final class chafenqiUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testLoginControlsExposeIdentifiersOnlyInDebug() {
        let app = XCUIApplication()
        // Override the saved session for this launch without modifying the persistent defaults.
        app.launchArguments = ["-JWT", ""]
        app.launch()

        #if DEBUG
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.secureTextFields["login.password"].exists)
        XCTAssertTrue(app.buttons["login.submit"].exists)
        #else
        XCTAssertTrue(app.staticTexts["查分器 NEW"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields.firstMatch.exists)
        XCTAssertTrue(app.secureTextFields.firstMatch.exists)
        XCTAssertTrue(app.buttons["登录"].exists)

        XCTAssertFalse(app.textFields["login.username"].exists)
        XCTAssertFalse(app.secureTextFields["login.password"].exists)
        XCTAssertFalse(app.buttons["login.submit"].exists)
        #endif
    }

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}
