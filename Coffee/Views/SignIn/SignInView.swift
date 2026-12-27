import SwiftUI
import AuthenticationServices
import CryptoKit

/// Sign in with Apple, or with your email: we send a six-digit code, you type it in. No passwords.
struct SignInView: View {
    @Environment(AppStore.self) private var store
    @State private var email = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var working = false
    @State private var problem: String?
    @State private var nonce = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Wordmark()
                .padding(.top, 28)
                .padding(.bottom, 56)

            Text(codeSent ? "Check your email" : "Sign in")
                .font(CoffeeFont.screenTitle)
                .foregroundStyle(Color.ink)
                .padding(.bottom, codeSent ? 10 : 28)
            if codeSent {
                Text("We sent a code to \(email).")
                    .font(CoffeeFont.body)
                    .foregroundStyle(Color.inkSoft)
                    .padding(.bottom, 28)
            }

            if !codeSent {
                SignInWithAppleButton(.signIn) { request in
                    nonce = Self.randomNonce()
                    request.requestedScopes = [.fullName, .email]
                    request.nonce = Self.sha256(nonce)
                } onCompletion: { result in
                    finishApple(result)
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 50)
                .clipShape(Capsule())
                .padding(.bottom, 26)

                SmallCapsLabel("Or with your email")
                    .padding(.bottom, 10)
            }

            Group {
                if codeSent {
                    TextField("Six-digit code", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                } else {
                    TextField("Your email", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit(next)
                }
            }
            .font(CoffeeFont.body)
            .foregroundStyle(Color.ink)
            .focused($focused)
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondaryPill))
            .padding(.bottom, 18)

            if let problem {
                Text(problem)
                    .font(CoffeeFont.newsreader(15))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.bottom, 14)
            }

            HStack(spacing: 18) {
                Button(codeSent ? "Sign in" : "Send a code", action: next)
                    .buttonStyle(.primaryPill)
                    .disabled(!ready || working)
                    .opacity(ready && !working ? 1 : 0.4)
                if codeSent {
                    Button("Use a different email") {
                        withAnimation(.easeOut(duration: 0.2)) {
                            codeSent = false
                            code = ""
                            problem = nil
                        }
                    }
                    .buttonStyle(.quiet)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.paper)
        .onChange(of: code) { _, new in
            if new.filter(\.isNumber).count == 6, !working { next() }
        }
    }

    private func finishApple(_ result: Result<ASAuthorization, Error>) {
        guard case .success(let auth) = result,
              let credential = auth.credential as? ASAuthorizationAppleIDCredential,
              let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
            // Closing the Apple sheet isn't a problem worth mentioning.
            if case .failure(let error) = result, (error as? ASAuthorizationError)?.code != .canceled {
                problem = "Sign in with Apple didn't go through. Try again, or use your email."
            }
            return
        }
        working = true
        problem = nil
        Task {
            defer { working = false }
            do {
                try await store.signInWithApple(idToken: token, nonce: nonce, givenName: credential.fullName?.givenName)
            } catch {
                problem = "Sign in with Apple didn't go through. Try again, or use your email."
            }
        }
    }

    static func randomNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private var ready: Bool {
        codeSent ? code.filter(\.isNumber).count == 6 : email.contains("@") && email.contains(".")
    }

    private func next() {
        guard ready, !working else { return }
        working = true
        problem = nil
        Task {
            defer { working = false }
            do {
                if codeSent {
                    try await store.verify(email: email, code: code)
                } else {
                    try await store.sendCode(to: email)
                    withAnimation(.easeOut(duration: 0.2)) { codeSent = true }
                    focused = true
                }
            } catch {
                problem = codeSent
                    ? "That code didn't work. Check it, or send a new one."
                    : "Couldn't send a code just now. Check your connection and try again."
            }
        }
    }
}

/// First sign-in only: the name friends will see on your posts.
struct NameView: View {
    @Environment(AppStore.self) private var store
    var title = "What do friends call you?"
    var onDone: (() -> Void)?
    @State private var name = ""
    @State private var working = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(CoffeeFont.screenTitle)
                .foregroundStyle(Color.ink)
                .padding(.top, 84)
                .padding(.bottom, 28)
            TextField("Your name", text: $name)
                .font(CoffeeFont.body)
                .foregroundStyle(Color.ink)
                .textContentType(.name)
                .submitLabel(.done)
                .onSubmit(save)
                .focused($focused)
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondaryPill))
                .padding(.bottom, 18)
            if let problem {
                Text(problem)
                    .font(CoffeeFont.newsreader(15))
                    .foregroundStyle(Color.inkSoft)
                    .padding(.bottom, 14)
            }
            Button("Continue", action: save)
                .buttonStyle(.primaryPill)
                .disabled(trimmed.isEmpty || working)
                .opacity(trimmed.isEmpty || working ? 0.4 : 1)
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.paper)
        .onAppear {
            name = store.me.name.isEmpty ? store.suggestedName : store.me.name
            focused = true
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        guard !trimmed.isEmpty, !working else { return }
        working = true
        problem = nil
        Task {
            defer { working = false }
            do {
                try await store.setName(trimmed)
                onDone?()
            } catch {
                problem = "Couldn't save that just now. Try again in a moment."
            }
        }
    }
}
