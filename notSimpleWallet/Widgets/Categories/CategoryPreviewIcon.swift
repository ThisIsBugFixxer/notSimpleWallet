import SwiftUI

/// Round coloured icon used to preview a category being created.
struct CategoryPreviewIcon: View {
    let symbolName: String
    let colorHex: String

    var body: some View {
        Image(systemName: symbolName)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Color(hex: colorHex), in: Circle())
    }
}
