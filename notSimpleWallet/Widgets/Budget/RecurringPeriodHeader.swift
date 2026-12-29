import SwiftUI

/// Daily to yearly picker with chevrons, and a subtle line between them.
struct RecurringPeriodHeader: View {

    @Binding var mode: TransactionPeriodMode
    @Binding var anchorDate: Date
    let period: BudgetPeriod?
    let walletStartDay: Int
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Period", selection: $mode) {
                ForEach(RecurringTotalCalculator.modes) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: mode) { _, _ in anchorDate = Date() }

            if let period {
                Text(TransactionPeriodCalculator.label(for: period))
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack {
                Button { move(-1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Previous period")
                Spacer()
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                Button { move(1) } label: { Image(systemName: "chevron.right") }
                    .accessibilityLabel("Next period")
                    .disabled(isLatest)
            }
            .buttonStyle(.borderless)
        }
    }

    private var isLatest: Bool {
        guard let period else { return false }
        return TransactionPeriodCalculator.isCurrentOrFuture(
            period, mode: mode, walletStartDay: walletStartDay
        )
    }

    private func move(_ offset: Int) {
        guard let period,
              let target = TransactionPeriodCalculator.anchorDate(
                steppingFrom: period, by: offset, mode: mode, walletStartDay: walletStartDay
              ) else { return }
        anchorDate = target
    }
}
