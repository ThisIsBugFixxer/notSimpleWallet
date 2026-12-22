import SwiftUI

/// The rounded material card used by the dashboard widgets.
struct DashboardCardStyle: ViewModifier {

    var minHeight: CGFloat?
    var alignment: Alignment

    func body(content: Content) -> some View {
        content
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: alignment)
            .background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: 24)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
            }
    }
}

extension View {

    func dashboardCard(
        minHeight: CGFloat? = nil,
        alignment: Alignment = .leading
    ) -> some View {
        modifier(DashboardCardStyle(minHeight: minHeight, alignment: alignment))
    }
}
