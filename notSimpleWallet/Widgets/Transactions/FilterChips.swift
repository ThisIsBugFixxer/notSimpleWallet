import SwiftUI

/// A single-choice row of capsule buttons that wraps onto a grid when narrow.
struct FilterChips<Option: Hashable & Identifiable & RawRepresentable>: View
where Option.RawValue == String {

    let options: [Option]
    @Binding var selection: Option

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(options) { option in
                    chip(option)
                }
            }
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 88), alignment: .leading)],
                alignment: .leading,
                spacing: 7
            ) {
                ForEach(options) { option in
                    chip(option)
                }
            }
        }
    }

    private func chip(_ option: Option) -> some View {
        let active = selection == option
        return Button {
            selection = option
        } label: {
            Text(option.rawValue)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(active ? Color.white : Color.primary)
                .background(
                    active ? Color.accentColor : Color.surfaceTertiary,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}
