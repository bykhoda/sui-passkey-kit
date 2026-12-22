import Foundation
@testable import SuiPasskeyWallet
import Testing

@Suite("Wallet configuration")
struct WalletConfigurationTests {
    @Test("A relying party ID selects the platform authenticator on any destination", arguments: [true, false])
    func platform(isSimulator: Bool) {
        let configuration = WalletConfiguration(
            infoDictionary: [WalletConfiguration.relyingPartyIDKey: " example.com "],
            isSimulator: isSimulator
        )

        #expect(configuration.authenticator == .platform(relyingPartyID: "example.com"))
    }

    @Test("Without a relying party ID the simulator uses the software authenticator", arguments: [nil, "", "  "] as [String?])
    func software(relyingPartyID: String?) {
        let infoDictionary = relyingPartyID.map { [WalletConfiguration.relyingPartyIDKey: $0] } ?? [:]

        #expect(WalletConfiguration(infoDictionary: infoDictionary, isSimulator: true).authenticator == .software)
    }

    @Test("Without a relying party ID a device has no authenticator")
    func unavailableOnDevice() {
        #expect(WalletConfiguration(infoDictionary: [:], isSimulator: false).authenticator == .unavailable)
    }

    @Test("The app says why it uses Face ID, or iOS asks for the passcode instead")
    func faceIDUsageDescription() throws {
        let description = try #require(Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") as? String)

        #expect(!description.isEmpty)
    }
}
