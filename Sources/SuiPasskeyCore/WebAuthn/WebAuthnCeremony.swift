enum WebAuthnCeremony: String, Sendable {
    case registration = "webauthn.create"
    case authentication = "webauthn.get"
}
