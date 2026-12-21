//  WalletSetupView.swift
//  notSimpleWallet
//  Created by Priyam Mehta on 01/12/2026.

import SwiftUI

struct WalletSetupView: View {

    @Environment(AppDependencies.self) private var dependencies
    private var walletManager: WalletManager { dependencies.walletManager }

    @Environment(\.dismiss) private var dismiss

    // MARK: - Form Properties

    @State private var walletName = ""
    @State private var currencyCode: Currency = .gbp
    @State private var budgetAmount = "1500"
    @State private var periodStartDay = 15

    // MARK: - Error Handling

    @State private var errorMessage = ""
    @State private var showError = false

    // MARK: - Main View

    var body: some View {
        Form {

            // MARK: Wallet Details

            Section("Wallet Details") {

                TextField(
                    "Wallet Name",
                    text: $walletName
                )

                Picker("Currency", selection: $currencyCode) {
                    ForEach(Currency.allCases) { currency in
                        Text(currency.displayValue)
                            .tag(currency)
                    }
                }
            }

            // MARK: Budget Settings

            Section("Budget Settings") {

                TextField(
                    "Monthly Budget",
                    text: $budgetAmount
                )

                Picker(
                    "Period Starts On",
                    selection: $periodStartDay
                ) {
                    ForEach(
                        FinancialPeriodRules.startDayOptions,
                        id: \.self
                    ) { day in
                        Text("\(day)")
                            .tag(day)
                    }
                }
            }

            // MARK: Create Wallet

            Section {

                Button("Create Wallet") {
                    createWallet()
                }
                .disabled(
                    walletName.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                )

            }

            // MARK: Information

            Section {
                Text(
                    "Your first wallet will automatically become your default wallet."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Create Your First Wallet")
        .alert(
            "Unable to Create Wallet",
            isPresented: $showError
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Create Wallet

    @MainActor
    private func createWallet() {

        // Validate budget input

        guard let amount = Decimal(
            string: budgetAmount,
            locale: Locale(identifier: "en_GB")
        ), amount >= 0 else {

            errorMessage = "Enter a valid, non-negative budget amount."
            showError = true
            return
        }

        // Create wallet

        do {
            try walletManager.createWallet(
                name: walletName,
                currencyCode: currencyCode,
                budgetAmount: amount,
                periodStartDay: periodStartDay
            )

            // Close the form after successful creation

            dismiss()

        } catch {

            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

