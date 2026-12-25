import XCTest
import SwiftData
@testable import notSimpleWallet

/// The sync rules, run against in-memory databases. No iCloud needed.
@MainActor
final class SyncTests: XCTestCase {

    private func makeDevice() throws -> AppDependencies {
        let device = try AppDependencies(inMemory: true)
        try device.categoryManager.seedDefaultsAndMigrate()
        return device
    }

    /// Delivers everything one device has waiting to another.
    @discardableResult
    private func send(
        from source: AppDependencies,
        to destination: AppDependencies
    ) throws -> String? {
        for key in try source.syncStore.pendingKeys() {
            if let item = try source.syncStore.item(for: key) {
                try destination.syncStore.apply(item)
            }
        }
        return try destination.syncStore.finishFetch()
    }

    private func transactions(_ device: AppDependencies) throws -> [WalletTransaction] {
        try device.modelContainer.mainContext.fetch(FetchDescriptor<WalletTransaction>())
    }

    /// Two devices that both hold one wallet with one transaction.
    private func makeSyncedPair() throws -> (AppDependencies, AppDependencies, Wallet, UUID) {
        let phone = try makeDevice()
        let mac = try makeDevice()
        let wallet = try phone.walletManager.createWallet(name: "Home", currencyCode: .gbp)
        let id = try phone.transactionManager.createTransaction(
            amount: 10, category: .food, walletID: wallet.id
        ).id
        try send(from: phone, to: mac)
        return (phone, mac, wallet, id)
    }

    private func edit(
        _ id: UUID, amount: Decimal, on device: AppDependencies
    ) throws {
        let transaction = try XCTUnwrap(device.transactionManager.fetchTransaction(id: id))
        try device.transactionManager.updateTransaction(
            transaction, amount: amount, direction: .expense, date: transaction.date,
            category: .food, note: "", walletID: transaction.walletID
        )
    }

    func testNewestEditWins() throws {
        let (phone, mac, _, id) = try makeSyncedPair()
        try edit(id, amount: 20, on: phone)
        try edit(id, amount: 30, on: mac)

        try send(from: phone, to: mac)
        try send(from: mac, to: phone)

        XCTAssertEqual(try transactions(phone).map(\.amount), [-30])
        XCTAssertEqual(try transactions(mac).map(\.amount), [-30])
    }

    func testNewerDeletionBeatsOlderEdit() throws {
        let (phone, mac, _, id) = try makeSyncedPair()
        try edit(id, amount: 20, on: phone)
        try mac.transactionManager.deleteTransaction(id: id)

        try send(from: phone, to: mac)
        try send(from: mac, to: phone)

        XCTAssertTrue(try transactions(phone).isEmpty)
        XCTAssertTrue(try transactions(mac).isEmpty)
    }

    func testDefaultCategoriesAreNotDuplicated() throws {
        let phone = try makeDevice()
        let mac = try makeDevice()

        try send(from: phone, to: mac)

        let categories = try mac.modelContainer.mainContext
            .fetch(FetchDescriptor<TransactionCategory>())
        XCTAssertEqual(categories.count, 6)
    }

    func testMergingCategoriesKeepsTheUsersColour() throws {
        let phone = try makeDevice()
        let context = phone.modelContainer.mainContext
        // A "Food" category from before sync, with its own ID and colour.
        try phone.syncStore.apply(SyncItem(
            key: SyncKey(.category, UUID()),
            updatedAt: Date(timeIntervalSince1970: 0),
            payload: try JSONEncoder().encode(CategoryPayload(
                name: "Food", symbolName: "fork.knife", colorHex: "000000",
                isPermanent: false, isFavourite: true, favouriteOrder: 0
            ))
        ))

        try phone.syncStore.finishFetch()

        let food = try context.fetch(FetchDescriptor<TransactionCategory>())
            .filter { $0.name == "Food" }
        XCTAssertEqual(food.map(\.colorHex), ["000000"])
    }

    func testWalletIsRestoredWhenAnotherDeviceAddedToIt() throws {
        let (phone, mac, wallet, id) = try makeSyncedPair()
        try mac.transactionManager.deleteTransaction(id: id)
        try send(from: mac, to: phone)
        let macWallet = try XCTUnwrap(mac.walletManager.fetchWallet(id: wallet.id))
        _ = try phone.transactionManager.createTransaction(
            amount: 5, category: .food, walletID: wallet.id
        )
        try mac.walletManager.deleteWallet(macWallet)

        let message = try send(from: mac, to: phone)

        XCTAssertNotNil(message)
        XCTAssertNotNil(try phone.walletManager.fetchWallet(id: wallet.id))
    }

    func testTwoDevicesGenerateOneRecurringPayment() throws {
        let (phone, mac, wallet, _) = try makeSyncedPair()
        let rule = try phone.recurringTransactionManager.createRecurringRule(
            amount: 5, direction: .expense, date: Date(), category: .bills,
            walletID: wallet.id, frequency: .daily
        )
        let macWallet = try XCTUnwrap(mac.walletManager.fetchWallet(id: wallet.id))
        // The rule arrives, but its first payment doesn't yet.
        let ruleItem = try XCTUnwrap(phone.syncStore.item(for: SyncKey(.rule, rule.id)))
        try mac.syncStore.apply(
            SyncItem(key: ruleItem.key, updatedAt: ruleItem.updatedAt, payload: ruleItem.payload)
        )
        // As if the Mac had not heard that this period was handled.
        let macRule = try XCTUnwrap(mac.recurringTransactionManager.fetchRecurringRule(id: rule.id))
        macRule.lastGeneratedDate = nil
        macRule.date = Calendar.current.startOfDay(for: Date())
        _ = try mac.cacheManager.refreshBudget(for: macWallet)

        try send(from: phone, to: mac)

        XCTAssertEqual(try transactions(mac).filter { $0.origin == .recurring }.count, 1)
    }

    func testDeletedCategoryFollowsItsReplacements() {
        let (first, second, other) = (UUID(), UUID(), UUID())

        func replacement(deleted: [UUID: UUID?]) -> UUID? {
            SyncMergeCalculator.replacementCategory(
                for: first, existing: [other], deleted: deleted, other: other
            )
        }

        var chain: [UUID: UUID?] = [:]
        chain.updateValue(second, forKey: first)
        chain.updateValue(nil, forKey: second)

        XCTAssertEqual(replacement(deleted: chain), other)
        XCTAssertNil(replacement(deleted: [:]))
    }

    func testDeletingRuleRemovesOnlyUntouchedFuturePayments() {
        let now = Date()
        let later = now.addingTimeInterval(86_400)
        let untouched = SyncMergeCalculator.untouched

        XCTAssertTrue(SyncMergeCalculator.removesOccurrence(dated: later, updatedAt: untouched, ruleDeletedAt: now))
        XCTAssertFalse(SyncMergeCalculator.removesOccurrence(dated: later, updatedAt: now, ruleDeletedAt: now))
        XCTAssertFalse(SyncMergeCalculator.removesOccurrence(dated: now, updatedAt: untouched, ruleDeletedAt: later))
    }
}
