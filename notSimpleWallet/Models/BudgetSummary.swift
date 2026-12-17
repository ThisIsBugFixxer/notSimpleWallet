//
//  BudgetSummary.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 12/12/2026.
//



import Foundation
import SwiftData

@Model
final class BudgetSummary {

    var id: UUID
    var walletID: UUID

    var periodStartDate: Date
    var periodEndDateExclusive: Date

    var budgetAmount: Decimal
    var totalExpenses: Decimal
    var totalIncome: Decimal

    var netSpending: Decimal
    var remainingBudget: Decimal

    var calculatedAt: Date
    
    var isDirty: Bool = false
    init(
        walletID: UUID,
        periodStartDate: Date,
        periodEndDateExclusive: Date,
        budgetAmount: Decimal,
        totalExpenses: Decimal,
        totalIncome: Decimal,
        netSpending: Decimal,
        remainingBudget: Decimal,
        
    ) {
        self.id = UUID()
        self.walletID = walletID

        self.periodStartDate = periodStartDate
        self.periodEndDateExclusive = periodEndDateExclusive

        self.budgetAmount = budgetAmount
        self.totalExpenses = totalExpenses
        self.totalIncome = totalIncome

        self.netSpending = netSpending
        self.remainingBudget = remainingBudget

        self.calculatedAt = Date()
        
        self.isDirty = false
    }
}
