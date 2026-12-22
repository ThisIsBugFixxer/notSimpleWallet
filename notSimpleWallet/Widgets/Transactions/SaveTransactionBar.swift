import SwiftUI

/// Bottom "Save Transaction" button bar.
struct SaveTransactionBar: View {

    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Text("Save Transaction")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.accentColor, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.regularMaterial)
    }
}
