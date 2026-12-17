//
//  notSimpleWalletTests.swift
//  notSimpleWalletTests
//
//  Created by Priyam Mehta on 03/12/2026.
//

import XCTest
@testable import notSimpleWallet

final class notSimpleWalletTests: XCTestCase {
    // Use UTC to avoid timezone and daylight-saving issues
    // affecting our date comparisons.

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    // Helper to create test dates.
    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) -> Date {

        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day
            )
        )!
    }

    // MARK: - Test 1: Start Day 15


    func testCurrentPeriodStartingOn15th() {

        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2026, 12, 20),
            startDay: 15,
            calendar: calendar
        )

        XCTAssertNotNil(result)

        XCTAssertEqual(
            result?.startDate,
            date(2026, 12, 15)
        )

        XCTAssertEqual(
            result?.endDate,
            date(2027, 1, 14)
        )
    }

    // MARK: - Test 2: Before Period Start

    func testDateBeforeConfiguredStartDay() {

        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2026, 12, 10),
            startDay: 15,
            calendar: calendar
        )

        XCTAssertEqual(
            result?.startDate,
            date(2026, 11, 15)
        )

        XCTAssertEqual(
            result?.endDate,
            date(2026, 12, 14)
        )
    }

    // MARK: - Test 3: February 2027

    func testFebruaryInNonLeapYear() {

        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2027, 2, 28),
            startDay: 31,
            calendar: calendar
        )

        XCTAssertEqual(
            result?.startDate,
            date(2027, 2, 28)
        )

        XCTAssertEqual(
            result?.endDate,
            date(2027, 3, 30)
        )
    }

    // MARK: - Test 4: February 2028

    func testFebruaryInLeapYear() {
        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2028, 2, 29),
            startDay: 31,
            calendar: calendar
        )

        XCTAssertEqual(result?.startDate, date(2028, 2, 29))
        XCTAssertEqual(result?.endDate, date(2028, 3, 30))
    
    }

    // MARK: - Test 5: Previous Period

    func testPreviousPeriod() {

        let current = BudgetPeriodCalculator.currentPeriod(
            containing: date(2026, 12, 20),
            startDay: 15,
            calendar: calendar
        )!

        let previous = BudgetPeriodCalculator.previousPeriod(
            before: current,
            startDay: 15,
            calendar: calendar
        )

        XCTAssertEqual(
            previous?.startDate,
            date(2026, 11, 15)
        )

        XCTAssertEqual(
            previous?.endDate,
            date(2026, 12, 14)
        )
    }

    // MARK: - Test 6: Next Period

    func testNextPeriod() {

        let current = BudgetPeriodCalculator.currentPeriod(
            containing: date(2026, 12, 20),
            startDay: 15,
            calendar: calendar
        )!

        let next = BudgetPeriodCalculator.nextPeriod(
            after: current,
            startDay: 15,
            calendar: calendar
        )

        XCTAssertEqual(
            next?.startDate,
            date(2027, 1, 15)
        )

        XCTAssertEqual(
            next?.endDate,
            date(2027, 2, 14)
        )
    }

    // MARK: - Test 7: Year Transition

    func testDecemberToJanuaryTransition() {

        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2027, 1, 10),
            startDay: 15,
            calendar: calendar
        )

        XCTAssertEqual(
            result?.startDate,
            date(2026, 12, 15)
        )

        XCTAssertEqual(
            result?.endDate,
            date(2027, 1, 14)
        )
    }

    // MARK: - Test 8: Invalid Start Day

    func testInvalidStartDay() {

        let result = BudgetPeriodCalculator.currentPeriod(
            containing: date(2026, 12, 20),
            startDay: 32,
            calendar: calendar
        )

        XCTAssertNil(result)
    }


    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testExample() throws {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // Any test you write for XCTest can be annotated as throws and async.
        // Mark your test throws to produce an unexpected failure when your test encounters an uncaught error.
        // Mark your test async to allow awaiting for asynchronous code to complete. Check the results with assertions afterwards.
        // XCTest Documentation
        // https://developer.apple.com/documentation/xctest
    }

    func testPerformanceExample() throws {
        // This is an example of a performance test case.
        measure {
            // Put the code you want to measure the time of here.
        }
    }

}
