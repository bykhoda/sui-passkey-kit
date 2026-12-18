import SuiPasskeyKit
@testable import SuiPasskeyWallet

actor AccountSignerReaderStub: AccountSignerReading {
    private(set) var requestCount = 0

    private let script: [[SuiAddress]]

    init(script: [[SuiAddress]] = []) {
        self.script = script
    }

    init(signers: [SuiAddress]) {
        self.init(script: [signers])
    }

    func signers(of address: SuiAddress) -> [SuiAddress] {
        defer { requestCount += 1 }
        return script.indices.contains(requestCount) ? script[requestCount] : script.last ?? [address]
    }
}
