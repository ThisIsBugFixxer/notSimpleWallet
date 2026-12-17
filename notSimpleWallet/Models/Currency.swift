//
//  Currency.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 01/12/2026.
//
import Foundation

enum Currency: String, CaseIterable, Identifiable, Codable {

    case gbp = "GBP"
    case eur = "EUR"
    case usd = "USD"
    case inr = "INR"

    var id: String {
        rawValue
    }

    var symbol: String {

        switch self {
        case .gbp: return "£"
        case .eur: return "€"
        case .usd: return "$"
        case .inr: return "₹"
        }
    }

    var displayName: String {

        switch self {
        case .gbp: return "British Pound"
        case .eur: return "Euro"
        case .usd: return "US Dollar"
        case .inr: return "Indian Rupee"
        }
    }

    var displayValue: String {
        "\(rawValue) (\(symbol))"
    }
}
