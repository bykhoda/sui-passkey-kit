import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@MainActor
@Suite("Send view model")
struct SendViewModelTests {
    private let explorer = WalletFixtures.explorer
    private let routes = SendRoutableSpy()

    @Test(
        "Refuses to send without a valid recipient and a positive amount",
        arguments: [
            ("0x2", "0"),
            ("0x2", "abc"),
            ("0x2", ""),
            ("not an address", "1"),
            ("", "1"),
        ]
    )
    func cannotSendInvalidInput(recipient: String, amount: String) async {
        let sender = SUITransferSpy(result: .success(WalletFixtures.effects()))
        let viewModel = SendViewModel(sender: sender, explorer: explorer, coordinator: routes)
        viewModel.recipient = recipient
        viewModel.amount = amount

        await viewModel.send()

        #expect(!viewModel.canSend)
        #expect(await sender.requests.isEmpty)
    }

    @Test("Sends the exact amount in MIST to the trimmed recipient and reports the transaction")
    func sendsTransfer() async throws {
        let recipient = try #require(WalletFixtures.recipient)
        let sender = SUITransferSpy(result: .success(WalletFixtures.effects(digest: "abc")))
        let viewModel = SendViewModel(sender: sender, explorer: explorer, coordinator: routes)
        viewModel.recipient = "  \(WalletFixtures.recipientText)\n"
        viewModel.amount = "1.25"

        await viewModel.send()

        #expect(await sender.requests == [TransferRequest(amount: 1_250_000_000, recipient: recipient)])
        #expect(viewModel.effects?.digest == "abc")
        #expect(viewModel.transactionURL?.absoluteString == "https://suiscan.xyz/devnet/tx/abc")
        #expect(routes.didSendCount == 1)
        #expect(!viewModel.isSending)
        #expect(!viewModel.canSend)
    }

    @Test("A failed transfer shows its reason and does not report a transaction")
    func failedTransfer() async {
        let error = PasskeyTransactionError.insufficientBalance(required: 2_000_000_000, available: 1_000_000_000)
        let viewModel = SendViewModel(sender: SUITransferSpy(result: .failure(error)), explorer: explorer, coordinator: routes)
        viewModel.recipient = WalletFixtures.recipientText
        viewModel.amount = "2"

        await viewModel.send()

        #expect(viewModel.errorMessage == ErrorMessage.text(for: error))
        #expect(viewModel.effects == nil)
        #expect(routes.didSendCount == 0)
        #expect(!viewModel.isSending)
        #expect(viewModel.canSend)
    }

    @Test("A dismissed passkey sheet shows no alert")
    func cancelledTransfer() async {
        let sender = SUITransferSpy(result: .failure(PasskeyAuthorizationError.cancelled))
        let viewModel = SendViewModel(sender: sender, explorer: explorer, coordinator: routes)
        viewModel.recipient = WalletFixtures.recipientText
        viewModel.amount = "1"

        await viewModel.send()

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.effects == nil)
    }

    @Test("Closing asks the coordinator to close the screen")
    func close() {
        let sender = SUITransferSpy(result: .success(WalletFixtures.effects()))
        let viewModel = SendViewModel(sender: sender, explorer: explorer, coordinator: routes)

        viewModel.close()

        #expect(routes.closeSendCount == 1)
    }
}
