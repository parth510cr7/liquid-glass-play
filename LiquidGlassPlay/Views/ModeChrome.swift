import SwiftUI

struct HomeButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "house.fill")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .buttonStyle(.plain)
    }
}

struct SubModePicker<T: Hashable & Identifiable>: View {
    @Binding var selection: T
    let options: [T]
    let labelFor: (T) -> String
    var accent: Color = .accentColor

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.id) { opt in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        selection = opt
                    }
                } label: {
                    Text(labelFor(opt))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selection == opt
                            ? AnyShapeStyle(Color.white)
                            : AnyShapeStyle(Color.primary.opacity(0.7)))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(
                                selection == opt
                                    ? AnyShapeStyle(accent.opacity(0.85))
                                    : AnyShapeStyle(Color.clear)
                            )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glassEffect(.regular, in: Capsule())
    }
}
