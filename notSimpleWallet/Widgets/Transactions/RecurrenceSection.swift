import SwiftUI

/// Form section for turning a new transaction into a recurring rule.
struct RecurrenceSection: View {

    @Binding var makeRecurring: Bool
    @Binding var frequency: Frequency
    @Binding var startOption: RecurrenceStartOption

    var body: some View {
        Section("Recurring") {
            Toggle("Make Recurring", isOn: $makeRecurring)

            if makeRecurring {
                Picker("Frequency", selection: $frequency) {
                    ForEach(Frequency.allCases) { item in
                        Text(item.rawValue.capitalized).tag(item)
                    }
                }

                Picker("Starts", selection: $startOption) {
                    ForEach(RecurrenceStartOption.allCases) { option in
                        Text(option.title(for: frequency)).tag(option)
                    }
                }

                Text(
                    startOption == .currentPeriod
                        ? "The first transaction is added now, using its scheduled date."
                        : "The first transaction is added when the selected period begins."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
    }
}
