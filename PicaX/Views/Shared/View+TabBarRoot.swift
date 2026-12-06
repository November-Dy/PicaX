import SwiftUI

extension View {
    @ViewBuilder
    func picaxTabBarRoot() -> some View {
        #if os(iOS)
        self
        #else
        self
        #endif
    }
}
