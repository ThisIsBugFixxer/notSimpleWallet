//
//  CacheManager.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 13/12/2026.
//



import Foundation
import Observation
import SwiftData

// MARK: - Cache Key

private struct BudgetSummaryCacheKey: Hashable {
    let walletID: UUID
    let periodStartDate: Date
}

// MARK: - Cache Manager

@MainActor
@Observable
final class CacheManager {

    /// Increases every time the budget has been recalculated after a data
    /// change. Screens read it so they redraw with the new figures.
    private(set) var revision = 0

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let budgetCalculator: BudgetCalculator

    // In-memory cache of budget summaries.
    @ObservationIgnored private var memoryCache: [BudgetSummaryCacheKey: BudgetSummary] = [:]

    init(context: ModelContext) {
        self.context = context
        self.budgetCalculator = BudgetCalculator(context: context)
    }

    // MARK: - Get Budget Summary

    func budgetSummary(
        for wallet: Wallet,
        asOf date: Date = Date(),
        calendar: Calendar = .current
    ) throws -> BudgetSummary {

        // Determine the financial period.
        guard let period = BudgetPeriodCalculator.currentPeriod(
            containing: date,
            startDay: wallet.periodStartDay,
            calendar: calendar
        ) else {
            throw BudgetCalculatorError.invalidPeriod
        }

        let periodStart = calendar.startOfDay(
            for: period.startDate
        )

        let key = BudgetSummaryCacheKey(
            walletID: wallet.id,
            periodStartDate: periodStart
        )

        let today = Date()

        // 1. Check the in-memory cache.
        if let cachedSummary = memoryCache[key],
           isFresh(cachedSummary, today: today, calendar: calendar) {
            return cachedSummary
        }

        // 2. Check the persistent SwiftData cache.
        let walletID = wallet.id

        let descriptor = FetchDescriptor<BudgetSummary>(
            predicate: #Predicate {
                $0.walletID == walletID &&
                $0.periodStartDate == periodStart
            }
        )

        if let storedSummary = try context.fetch(descriptor).first,
           isFresh(storedSummary, today: today, calendar: calendar) {

            memoryCache[key] = storedSummary
            return storedSummary
        }

        // 3. Cache is missing or stale. Recalculate.
        let refreshedSummary = try budgetCalculator.refreshBudget(
            for: wallet,
            asOf: date,
            calendar: calendar
        )

        // 4. Store the refreshed summary in memory.
        memoryCache[key] = refreshedSummary

        return refreshedSummary
    }

    // MARK: - Force Refresh

    func refreshBudget(
        for wallet: Wallet,
        asOf date: Date = Date(),
        calendar: Calendar = .current
    ) throws -> BudgetSummary {

        let summary = try budgetCalculator.refreshBudget(
            for: wallet,
            asOf: date,
            calendar: calendar
        )

        let key = BudgetSummaryCacheKey(
            walletID: wallet.id,
            periodStartDate: calendar.startOfDay(
                for: summary.periodStartDate
            )
        )

        memoryCache[key] = summary

        return summary
    }

    // MARK: - Refresh After A Data Change

    /// Recalculates a wallet's budget right after its transactions changed
    /// (and were saved), then tells observing screens to redraw.
    ///
    /// A failure is not fatal: the summary stays marked as outdated and is
    /// rebuilt the next time a screen asks for it.
    func refreshAfterChange(walletID: UUID) {

        let descriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate { $0.id == walletID }
        )

        if let wallet = try? context.fetch(descriptor).first {
            _ = try? refreshBudget(for: wallet)
        }

        revision += 1
    }

    // MARK: - Invalidate Cache

    func invalidate(walletID: UUID) throws {

        // Remove this wallet's entries from memory.
        let keysToRemove = memoryCache.keys.filter {
            $0.walletID == walletID
        }

        for key in keysToRemove {
            memoryCache.removeValue(forKey: key)
        }

        // Mark its persistent summaries as outdated.
        let descriptor = FetchDescriptor<BudgetSummary>(
            predicate: #Predicate {
                $0.walletID == walletID
            }
        )

        let summaries = try context.fetch(descriptor)

        for summary in summaries {
            summary.isDirty = true
        }

        // The calling manager saves the shared context
        // after its transaction or recurring-rule changes.
    }

    // MARK: - Check Freshness

    private func isFresh(
        _ summary: BudgetSummary,
        today: Date,
        calendar: Calendar
    ) -> Bool {

        return !summary.isDirty &&
            calendar.isDate(
                summary.calculatedAt,
                inSameDayAs: today
            )
    }
}
