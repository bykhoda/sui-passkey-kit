import SwiftUI

struct ErrorAlert: ViewModifier {
    @Binding var message: String?

    private var isPresented: Binding<Bool> {
        Binding(
            get: { message != nil },
            set: { isPresented in
                if !isPresented {
                    message = nil
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content.alert("Something went wrong", isPresented: isPresented, presenting: message) { _ in
        } message: { text in
            Text(text)
        }
    }
}

extension View {
    func errorAlert(_ message: Binding<String?>) -> some View {
        modifier(ErrorAlert(message: message))
    }
}
