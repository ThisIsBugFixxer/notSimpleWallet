//
//  TransactionOrigin.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 06/12/2026.
//

import Foundation

enum TransactionOrigin: String, Codable, CaseIterable, Identifiable {
    case manual
    case recurring

    var id: String {
        rawValue
    }
}

