import XCTest
@testable import PiksCore

final class PiksPermanentDeletionTests: XCTestCase {
    func testAcceptsTheWordInAnyCaseAndWithSpacesAroundIt() {
        for input in ["delete", "DELETE", "Delete", "  delete ", "delete\n"] {
            XCTAssertTrue(PiksPermanentDeletion.isConfirmed(input), input)
        }
    }

    func testRejectsEverythingElse() {
        for input in ["", " ", "delet", "deleted", "de lete", "delete forever", "yes"] {
            XCTAssertFalse(PiksPermanentDeletion.isConfirmed(input), input)
        }
    }

    func testSaysHowManyItemsGo() {
        XCTAssertEqual(
            PiksPermanentDeletion.message(itemCount: 12),
            "12 items will be deleted forever. This can't be undone."
        )
        XCTAssertEqual(
            PiksPermanentDeletion.message(itemCount: 1),
            "1 item will be deleted forever. This can't be undone."
        )
        XCTAssertEqual(
            PiksPermanentDeletion.message(itemCount: 12, size: "48 MB"),
            "12 items (48 MB) will be deleted forever. This can't be undone."
        )
        XCTAssertEqual(
            PiksPermanentDeletion.message(itemCount: 0),
            "Everything in Trash will be deleted forever. This can't be undone."
        )
    }
}
