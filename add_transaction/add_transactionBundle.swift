//
//  add_transactionBundle.swift
//  add_transaction
//
//  Created by Priyam Mehta on 24/12/2026.
//

import WidgetKit
import SwiftUI

@main
struct add_transactionBundle: WidgetBundle {
    var body: some Widget {
        AmountLeftWidget()
        CategorySplitWidget()
        RecentTransactionsWidget()
    }
}
