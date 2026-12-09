import SwiftUI

struct EmptyStateView: View {
    let title: String
    let systemImage: String
    var message: String = ""
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if !message.isEmpty {
                Text(message)
            }
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .liquidGlassButton(prominent: true)
            }
        }
    }
}
