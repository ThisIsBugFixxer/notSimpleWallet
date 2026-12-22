import XCTest
@testable import notSimpleWallet

final class TransactionCategoryResolverTests: XCTestCase {

    func testSortedByNameIgnoresCase() {
        let categories = [
            TestSupport.category("travel"),
            TestSupport.category("Bills"),
            TestSupport.category("food")
        ]

        let names = TransactionCategoryResolver.sortedByName(categories).map(\.name)

        XCTAssertEqual(names, ["Bills", "food", "travel"])
    }

    func testFavouritesAreOrderedAndLimitedToFour() {
        let categories = (0..<6).map {
            TestSupport.category("C\($0)", favourite: true, order: 6 - $0)
        } + [TestSupport.category("NotFavourite")]

        let favourites = TransactionCategoryResolver.favourites(categories)

        XCTAssertEqual(favourites.count, TransactionCategoryResolver.favouriteLimit)
        XCTAssertEqual(favourites.map(\.name), ["C5", "C4", "C3", "C2"])
    }

    func testSelectedCategoryPrefersSelectedID() {
        let food = TestSupport.category("Food")
        let other = TestSupport.category("Other", permanent: true)

        let result = TransactionCategoryResolver.selectedCategory(
            selectedID: food.id,
            legacyName: "Other",
            categories: [food, other]
        )

        XCTAssertEqual(result?.id, food.id)
    }

    func testSelectedCategoryFallsBackToLegacyNamePermanentThenFirst() {
        let food = TestSupport.category("Food")
        let other = TestSupport.category("Other", permanent: true)

        XCTAssertEqual(
            TransactionCategoryResolver.selectedCategory(
                selectedID: nil, legacyName: "food", categories: [other, food]
            )?.id,
            food.id
        )

        XCTAssertEqual(
            TransactionCategoryResolver.selectedCategory(
                selectedID: nil, legacyName: "Unknown", categories: [food, other]
            )?.id,
            other.id
        )

        XCTAssertEqual(
            TransactionCategoryResolver.selectedCategory(
                selectedID: nil, legacyName: "Unknown", categories: [food]
            )?.id,
            food.id
        )

        XCTAssertNil(
            TransactionCategoryResolver.selectedCategory(
                selectedID: nil, legacyName: "Unknown", categories: []
            )
        )
    }

    func testDefaultCategoryIDKeepsValidCurrentSelection() {
        let food = TestSupport.category("Food")
        let other = TestSupport.category("Other", permanent: true)

        XCTAssertEqual(
            TransactionCategoryResolver.defaultCategoryID(
                current: food.id, legacyName: "Other", categories: [food, other]
            ),
            food.id
        )

        XCTAssertEqual(
            TransactionCategoryResolver.defaultCategoryID(
                current: UUID(), legacyName: "Other", categories: [food, other]
            ),
            other.id
        )
    }

    func testMatchingCategoryByIDThenName() {
        let food = TestSupport.category("Food")

        XCTAssertEqual(
            TransactionCategoryResolver.matchingCategory(
                categoryID: food.id, legacyName: "x", categories: [food]
            )?.id,
            food.id
        )

        XCTAssertEqual(
            TransactionCategoryResolver.matchingCategory(
                categoryID: nil, legacyName: "FOOD", categories: [food]
            )?.id,
            food.id
        )

        XCTAssertNil(
            TransactionCategoryResolver.matchingCategory(
                categoryID: nil, legacyName: "None", categories: [food]
            )
        )
    }
}
