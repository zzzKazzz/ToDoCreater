import AuthenticationServices
import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var auth: AuthViewModel

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            VStack(spacing: 8) {
                Text("TODOCreater")
                    .font(.largeTitle.bold())
                Text("夜に明日を置いて、朝に取りかかる")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            SignInWithAppleButton(.signIn, onRequest: auth.handleAppleRequest, onCompletion: auth.handleAppleCompletion)
                .signInWithAppleButtonStyle(.black)
                .frame(height: 52)
                .padding(.horizontal, 24)
            if let errorMessage = auth.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            Spacer().frame(height: 40)
        }
    }
}
