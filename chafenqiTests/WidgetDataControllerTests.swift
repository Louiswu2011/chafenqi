//
//  WidgetDataControllerTests.swift
//  chafenqiTests
//

import CoreData
import XCTest
@testable import chafenqi

final class WidgetDataControllerTests: XCTestCase {
    private func makeController() -> WidgetDataController {
        WidgetDataController(storeURL: URL(fileURLWithPath: "/dev/null"))
    }

    private func fetch(_ controller: WidgetDataController, username: String) throws -> [WidgetUser] {
        let context = controller.container.newBackgroundContext()
        var result: [WidgetUser] = []
        var thrown: Error?
        context.performAndWait {
            let request = WidgetUser.fetchRequest()
            request.predicate = NSPredicate(format: "username == %@", username)
            do {
                result = try context.fetch(request)
                // Touch attributes inside the context's queue so the objects stay usable.
                _ = result.map { $0.isPremium }
            } catch {
                thrown = error
            }
        }
        if let thrown { throw thrown }
        return result
    }

    func testSavePersistsData() throws {
        let controller = makeController()
        try controller.save(data: WidgetData(username: "alice", isPremium: false))

        let users = try fetch(controller, username: "alice")
        XCTAssertEqual(users.count, 1)
    }

    func testSaveTwiceUpdatesInsteadOfDuplicating() throws {
        let controller = makeController()
        try controller.save(data: WidgetData(username: "bob", isPremium: false))
        try controller.save(data: WidgetData(username: "bob", isPremium: true))

        let users = try fetch(controller, username: "bob")
        XCTAssertEqual(users.count, 1)
        let context = controller.container.newBackgroundContext()
        context.performAndWait {
            let request = WidgetUser.fetchRequest()
            request.predicate = NSPredicate(format: "username == %@", "bob")
            let premium = (try? context.fetch(request))?.first?.isPremium
            XCTAssertEqual(premium, true)
        }
    }

    func testSecondControllerCanBeCreated() {
        // The managed object model must be loaded only once.
        _ = makeController()
        _ = makeController()
    }
}
