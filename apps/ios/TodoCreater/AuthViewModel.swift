import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseFirestore
import Foundation
import UserNotifications

@MainActor
final class AuthViewModel: ObservableObject {
    @Published var user: User?
    @Published var errorMessage: String?
    @Published var isBusy = false

    private var currentNonce: String?
    private var handle: AuthStateDidChangeListenerHandle?

    func start() {
        guard handle == nil else { return }
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.user = user
                if let user {
                    await self?.ensureUserDoc(uid: user.uid)
                    await self?.requestNotifications()
                    if let token = FCMTokenStore.token {
                        await self?.saveToken(token, uid: user.uid)
                    }
                }
            }
        }

        FCMTokenStore.onChange = { [weak self] token in
            Task { @MainActor in
                guard let uid = self?.user?.uid else { return }
                await self?.saveToken(token, uid: uid)
            }
        }
    }

    func handleAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func handleAppleCompletion(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            if (error as NSError).code != 1001 {
                errorMessage = error.localizedDescription
            }
        case .success(let authorization):
            Task { await signIn(with: authorization) }
        }
    }

    func signOut() {
        try? Auth.auth().signOut()
    }

    private func signIn(with authorization: ASAuthorization) async {
        guard
            let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
            let tokenData = credential.identityToken,
            let idToken = String(data: tokenData, encoding: .utf8),
            let nonce = currentNonce
        else {
            errorMessage = "Apple ID のトークンを取得できませんでした"
            return
        }

        isBusy = true
        defer { isBusy = false }

        do {
            let firebaseCredential = OAuthProvider.appleCredential(
                withIDToken: idToken,
                rawNonce: nonce,
                fullName: credential.fullName
            )
            _ = try await Auth.auth().signIn(with: firebaseCredential)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func ensureUserDoc(uid: String) async {
        do {
            try await Firestore.firestore().collection("users").document(uid).setData(
                ["updatedAt": FieldValue.serverTimestamp()],
                merge: true
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func requestNotifications() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    private func saveToken(_ token: String, uid: String) async {
        let docId = token.replacingOccurrences(of: "/", with: "_")
        do {
            try await Firestore.firestore()
                .collection("users")
                .document(uid)
                .collection("fcmTokens")
                .document(docId)
                .setData(
                    [
                        "token": token,
                        "platform": "ios",
                        "updatedAt": FieldValue.serverTimestamp(),
                    ],
                    merge: true
                )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func randomNonce(length: Int = 32) -> String {
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess)
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String(bytes.map { charset[Int($0) % charset.count] })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
