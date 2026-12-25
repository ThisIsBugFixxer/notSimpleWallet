//
//  WalletManager.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 01/12/2026.
//
import Foundation
import SwiftData

@MainActor
final class WalletManager {
    
    private let context: ModelContext
    private let cacheManager: CacheManager?
    private let journal: SyncJournal?
    
    init(
        context: ModelContext,
        cacheManager: CacheManager? = nil,
        journal: SyncJournal? = nil
    ) {
        self.context = context
        self.cacheManager = cacheManager
        self.journal = journal
    }
    
    // MARK: - CREATE
    
    
    func createWallet(
        name: String,
        currencyCode: Currency,
        budgetAmount: Decimal = 0,
        periodStartDay: Int = 1,
        isDefault: Bool = false
    ) throws -> Wallet {
        
        // Validate wallet name
        let trimmedName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        
        guard !trimmedName.isEmpty else {
            throw WalletManagerError.invalidName
        }
        
        // Validate financial period
        guard FinancialPeriodRules.isValidStartDay(periodStartDay) else {
            throw WalletManagerError.invalidPeriodStartDay
        }
        
        // Validate budget
        guard budgetAmount >= 0 else {
            throw WalletManagerError.invalidBudget
        }
        
        // Fetch existing wallets
        let existingWallets = try fetchWallets()
        
        // First wallet must always be the default wallet
        let shouldBeDefault = isDefault || existingWallets.isEmpty
        
        // Remove default status from other wallets if necessary
        if shouldBeDefault {
            for wallet in existingWallets where wallet.isDefault {
                wallet.isDefault = false
                try journal?.saved(wallet)
            }
        }
        
        // Create wallet
        let wallet = Wallet(
            name: trimmedName,
            currencyCode: currencyCode,
            budgetAmount: budgetAmount,
            periodStartDay: periodStartDay,
            isDefault: shouldBeDefault
        )
        
        context.insert(wallet)
        try journal?.saved(wallet)
        try context.save()
        
        return wallet
    }
    
    
    
    // MARK: - READ
    
    func fetchWallets() throws -> [Wallet] {
        
        let descriptor = FetchDescriptor<Wallet>(
            sortBy: [
                SortDescriptor(\.createdAt, order: .forward)
            ]
        )
        
        return try context.fetch(descriptor)
    }
    
    
    func fetchWallet(id: UUID) throws -> Wallet? {
        
        let descriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate {
                $0.id == id
            }
        )
        
        return try context.fetch(descriptor).first
    }
    
    
    // MARK: - UPDATE
    
    func updateWallet(
        _ wallet: Wallet,
        name: String,
        currencyCode: Currency,
        budgetAmount: Decimal,
        periodStartDay: Int
    ) throws {
        
        guard !name.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty else {
            throw WalletManagerError.invalidName
        }
        
        guard (FinancialPeriodRules.isValidStartDay(periodStartDay)) else {
            throw WalletManagerError.invalidPeriodStartDay
        }
        
        guard budgetAmount >= 0 else {
            throw WalletManagerError.invalidBudget
        }
        
        wallet.name = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        
        wallet.currencyCode = currencyCode
        wallet.budgetAmount = budgetAmount
        wallet.periodStartDay = periodStartDay
        
        // The cached budget summary depends on the budget amount and the
        // period start day, so mark it outdated.
        try cacheManager?.invalidate(walletID: wallet.id)
        try journal?.saved(wallet)
        
        try context.save()
    }
    
    
    /// For screens that hold a copy: the wallet may have been deleted since.
    func updateWallet(
        id: UUID,
        name: String,
        currencyCode: Currency,
        budgetAmount: Decimal,
        periodStartDay: Int
    ) throws {
        guard let wallet = try fetchWallet(id: id) else {
            throw WalletManagerError.walletNotFound
        }
        try updateWallet(
            wallet,
            name: name,
            currencyCode: currencyCode,
            budgetAmount: budgetAmount,
            periodStartDay: periodStartDay
        )
    }
    
    
    // MARK: - SET DEFAULT
    
    func setDefaultWallet(_ wallet: Wallet) throws {
        
        let wallets = try fetchWallets()
        
        guard wallets.contains(where: { $0.id == wallet.id }) else {
            throw WalletManagerError.walletNotFound
        }
        
        for existingWallet in wallets {
            let isDefault = existingWallet.id == wallet.id
            guard existingWallet.isDefault != isDefault else { continue }
            existingWallet.isDefault = isDefault
            try journal?.saved(existingWallet)
        }
        
        try context.save()
    }
    
    
    // MARK: - DELETE
    
    
    func deleteWallet(_ wallet: Wallet) throws {
        
        let walletID = wallet.id
        
        // Check for existing transactions
        let transactionDescriptor = FetchDescriptor<WalletTransaction>(
            predicate: #Predicate {
                $0.walletID == walletID
            }
        )
        
        // Check for recurring rules
        let recurringDescriptor = FetchDescriptor<RecurringTransaction>(
            predicate: #Predicate {
                $0.walletID == walletID
            }
        )
        
        let hasTransactions =
        try context.fetchCount(transactionDescriptor) > 0
        
        let hasRecurringRules =
        try context.fetchCount(recurringDescriptor) > 0
        
        // Prevent deleting a wallet that is still in use
        guard !hasTransactions && !hasRecurringRules else {
            throw WalletManagerError.walletInUse
        }
        
        // Set another wallet as default if necessary
        if wallet.isDefault {
            let remainingWallets = try fetchWallets()
                .filter { $0.id != wallet.id }
            
            if let next = remainingWallets.first {
                next.isDefault = true
                try journal?.saved(next)
            }
        }
        
        try journal?.deleted(SyncKey(.wallet, walletID))
        context.delete(wallet)
        try context.save()
    }
    
    
    
    func deleteWallet(id: UUID) throws {
        guard let wallet = try fetchWallet(id: id) else {
            throw WalletManagerError.walletNotFound
        }
        try deleteWallet(wallet)
    }
    
    
    // MARK: - ERRORS
    
    enum WalletManagerError: LocalizedError {
        
        case invalidName
        case invalidPeriodStartDay
        case invalidBudget
        case walletNotFound
        case walletInUse
        
        var errorDescription: String? {
            
            switch self {
                
            case .invalidName:
                return "Wallet name cannot be empty."
                
            case .invalidPeriodStartDay:
                return "Period start day must be between 1 and 31."
                
            case .invalidBudget:
                return "Budget cannot be negative."
                
            case .walletNotFound:
                return "Wallet could not be found."
                
            case .walletInUse:
                return "Wallet contains transactions or recurring rules."
            }
        }
    }
}
