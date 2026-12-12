import Foundation
import SuiPasskeyKit

public enum PasskeyAccountStoreCall: Equatable, Sendable {
    case accounts
    case save(PasskeyAccount)
    case removeAccount(Data)
}
