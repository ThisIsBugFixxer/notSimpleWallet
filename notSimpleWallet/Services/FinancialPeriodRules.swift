//
//  FinancialPeriodRules.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 01/12/2026.
//
import Foundation

enum FinancialPeriodRules {

    // MARK: - Constants

    static let minimumStartDay = 1
    static let maximumStartDay = 31

    static let startDayOptions = Array(
        minimumStartDay...maximumStartDay
    )

    // MARK: - Validation

    static func isValidStartDay(_ day: Int) -> Bool {
        startDayOptions.contains(day)
    }

    // MARK: - Month Calculations

    static func daysInMonth(
        containing date: Date,
        calendar: Calendar = .current
    ) -> Int? {

        return calendar.range(
            of: .day,
            in: .month,
            for: date
        )?.count
    }

    // MARK: - Effective Start Day

    static func effectiveStartDay(
        anchorDay: Int,
        inMonth date: Date,
        calendar: Calendar = .current
    ) -> Int? {

        guard isValidStartDay(anchorDay),
              let monthDays = daysInMonth(
                containing: date,
                calendar: calendar
              ) else {
            return nil
        }

        return min(anchorDay, monthDays)
    }
}
