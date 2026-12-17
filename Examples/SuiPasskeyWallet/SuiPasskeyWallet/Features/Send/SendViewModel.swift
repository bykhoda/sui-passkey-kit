import Foundation
import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class SendViewModel {
    var recipient = ""
    var amount = ""
    var errorMessage: String?

    private(set) var isSending = false
    private(set) var effects: SuiTransactionEffects?

    private let sender: any SUITransferring
    private let explorer: SuiExplorer

    @ObservationIgnored private weak var coordinator: (any SendRoutable)?

    init(sender: any SUITransferring, explorer: SuiExplorer, coordinator: any SendRoutable) {
        self.sender = sender
        self.explorer = explorer
        self.coordinator = coordinator
    }

    var recipientAddress: SuiAddress? {
        SuiAddress(recipient.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var parsedAmount: SUIAmount? {
        SUIAmount(amount).flatMap { $0.mist > 0 ? $0 : nil }
    }

    var canSend: Bool {
        recipientAddress != nil && parsedAmount != nil && !isSending && effects == nil
    }

    var transactionURL: URL? {
        effects.flatMap { explorer.transactionURL(digest: $0.digest) }
    }

    func send() async {
        guard canSend, let recipientAddress, let parsedAmount else {
            return
        }
        isSending = true
        do {
            effects = try await sender.transferSUI(amount: parsedAmount.mist, to: recipientAddress)
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
        isSending = false
        if effects != nil {
            await coordinator?.didSend()
        }
    }

    func close() {
        coordinator?.closeSend()
    }
}

extension SendViewModel: Identifiable {}
