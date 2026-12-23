import SwiftUI

/// Start and end dates of the current financial period.
struct FinancialPeriodCard: View {

    let period: BudgetPeriod

    var body: some View {

        VStack(alignment: .leading, spacing: 8) {

            Text("Financial Period")
                .font(.headline)

            LabeledContent(
                "Starts",
                value: period.startDate.formatted(
                    date: .long,
                    time: .omitted
                )
            )

            LabeledContent(
                "Ends",
                value: period.endDate.formatted(
                    date: .long,
                    time: .omitted
                )
            )
        }
        .padding(20)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }
}
