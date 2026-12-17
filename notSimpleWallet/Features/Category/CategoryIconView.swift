import SwiftUI

struct CategoryIconView: View {
    let category: TransactionCategory
    var size: CGFloat = 42
    var isSelected: Bool = false

    var body: some View {
        Image(systemName: category.symbolName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: category.colorHex), in: Circle())
            .overlay {
                if isSelected {
                    Circle()
                        .stroke(Color.accentColor, lineWidth: 3)
                        .padding(-3)
                }
            }
            .accessibilityLabel(category.name)
    }
}
