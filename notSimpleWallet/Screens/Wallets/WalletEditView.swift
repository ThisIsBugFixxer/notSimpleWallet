//
//  WalletEditView.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 02/12/2026.
//
import SwiftUI

struct WalletEditView: View {
    let wallet: WalletSnapshot
    @Environment(AppDependencies.self) private var dependencies
    private var walletManager: WalletManager { dependencies.walletManager }

    @Environment(\.dismiss) private var dismiss

    // MARK: - Form Properties

    @State private var name: String
    @State private var currency: Currency
    @State private var budgetText: String
    @State private var periodStartDay: Int

    // MARK: - Error Handling

    @State private var showError = false
    @State private var errorMessage = ""

    // MARK: - Initialisation

    init(wallet: WalletSnapshot) {
        self.wallet = wallet

        _name = State(initialValue: wallet.name)
        _currency = State(initialValue: wallet.currencyCode)
        _budgetText = State(
            initialValue: MoneyFormatter.editingText(for: wallet.budgetAmount)
        )
        _periodStartDay = State(
            initialValue: wallet.periodStartDay
        )
    }

    // MARK: - View

    var body: some View {
        Form {
            Section("Wallet Details") {
                TextField("Wallet Name", text: $name)

                Picker("Currency", selection: $currency) {
                    ForEach(Currency.allCases) { currency in
                        Text(currency.displayValue)
                            .tag(currency)
                    }
                }
            }

            Section("Budget") {
                TextField("Budget Amount", text: $budgetText)
            }

            Section("Financial Period") {
                Picker("Period Starts On", selection: $periodStartDay) {
                    ForEach(
                        FinancialPeriodRules.startDayOptions,
                        id: \.self
                    ) { day in
                        Text("Day \(day)")
                            .tag(day)
                    }
                }
            }
        }
        .navigationTitle("Edit Wallet")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    saveWallet()
                }
            }
        }
        .alert("Unable to Update Wallet", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Save Wallet

    private func saveWallet() {
        guard let budget = MoneyFormatter.amount(from: budgetText) else {
            errorMessage = "Please enter a valid budget amount."
            showError = true
            return
        }

        do {
            try walletManager.updateWallet(
                id: wallet.id,
                name: name,
                currencyCode: currency,
                budgetAmount: budget,
                periodStartDay: periodStartDay
            )

            dismiss()

        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

