//
//  Frequency.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 06/12/2026.
//



import Foundation

enum Frequency: String, Codable, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly
    case yearly

    var id: String {
        rawValue
    }
}
