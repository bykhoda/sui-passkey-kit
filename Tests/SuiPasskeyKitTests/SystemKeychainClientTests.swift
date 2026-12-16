import Foundation
import Security
@testable import SuiPasskeyKit
import Testing

@Suite("System Keychain client")
struct SystemKeychainClientTests {
    private static let service = "tests.SuiPasskeyKit"
    private static let data = Data([0x01, 0x02])

    private let services = KeychainServicesSpy()

    @Test(
        "Scopes every operation to the data protection keychain, the service, the access group and the sync setting",
        arguments: [true, false]
    )
    func scopesEveryOperation(isSynchronizable: Bool) throws {
        let client = makeClient(accessGroup: "TEAMID.group.wallet", isSynchronizable: isSynchronizable)
        services.answerUpdate(errSecItemNotFound, errSecSuccess)

        _ = try client.items(service: Self.service)
        try client.write(Self.data, service: Self.service, account: "alice")
        try client.write(Self.data, service: Self.service, account: "alice")
        try client.delete(service: Self.service, account: "alice")
        try client.deleteAll(service: Self.service)

        let queries = services.copyMatchingQueries + services.updates.map(\.query) + services.additions + services.deletions
        #expect(queries.count == 6)
        for query in queries {
            #expect(query[kSecClass as String] as? String == kSecClassGenericPassword as String)
            #expect(query[kSecAttrService as String] as? String == Self.service)
            #expect(query[kSecUseDataProtectionKeychain as String] as? Bool == true)
            #expect(query[kSecAttrSynchronizable as String] as? Bool == isSynchronizable)
            #expect(query[kSecAttrAccessGroup as String] as? String == "TEAMID.group.wallet")
        }
        #expect(try #require(services.copyMatchingQueries.first)[kSecMatchLimit as String] as? String == kSecMatchLimitAll as String)
        #expect(services.additions.allSatisfy { $0[kSecAttrAccount as String] as? String == "alice" })
    }

    @Test("Leaves the access group to the system by default")
    func omitsDefaultAccessGroup() throws {
        _ = try makeClient().items(service: Self.service)

        #expect(try #require(services.copyMatchingQueries.first)[kSecAttrAccessGroup as String] == nil)
    }

    @Test("Returns no items when the service has none")
    func returnsNoItems() throws {
        services.answerCopyMatching(status: errSecItemNotFound)

        #expect(try makeClient().items(service: Self.service).isEmpty)
    }

    @Test("Returns items oldest first")
    func sortsItemsByCreationDate() throws {
        let newer = Self.attributes(account: "newer", creationDate: Date(timeIntervalSince1970: 2))
        let older = Self.attributes(account: "older", creationDate: Date(timeIntervalSince1970: 1))
        services.answerCopyMatching(status: errSecSuccess, result: [newer, older] as NSArray)

        let items = try makeClient().items(service: Self.service)

        #expect(items.map(\.account) == ["older", "newer"])
        #expect(items.map(\.data) == [Self.data, Self.data])
    }

    @Test("Orders items created at the same moment by name, so the order never changes between reads")
    func breaksCreationDateTies() throws {
        let sameDate = Date(timeIntervalSince1970: 1)
        let unordered = ["carol", "alice", "bob"].map { Self.attributes(account: $0, creationDate: sameDate) }
        services.answerCopyMatching(status: errSecSuccess, result: unordered as NSArray)

        #expect(try makeClient().items(service: Self.service).map(\.account) == ["alice", "bob", "carol"])
    }

    @Test("Rejects results in an unexpected format", arguments: SystemKeychainClientTests.unexpectedResults)
    func rejectsUnexpectedResult(result: Fixture) {
        services.answerCopyMatching(status: errSecSuccess, result: result.value)

        #expect(throws: KeychainError.unexpectedItemData) {
            try makeClient().items(service: Self.service)
        }
    }

    @Test("Surfaces unexpected read statuses")
    func surfacesReadStatus() {
        services.answerCopyMatching(status: errSecInteractionNotAllowed)

        #expect(throws: KeychainError.unexpectedStatus(errSecInteractionNotAllowed)) {
            try makeClient().items(service: Self.service)
        }
    }

    @Test("Updates an existing item in place")
    func updatesExistingItem() throws {
        try makeClient().write(Self.data, service: Self.service, account: "alice")

        #expect(services.calls.count == 1)
        let (query, attributes) = try #require(services.updates.first)
        #expect(query[kSecAttrAccount as String] as? String == "alice")
        #expect(attributes[kSecValueData as String] as? Data == Self.data)
    }

    @Test("Adds a missing item with an accessibility class that matches the sync setting", arguments: [true, false])
    func addsMissingItem(isSynchronizable: Bool) throws {
        services.answerUpdate(errSecItemNotFound)

        try makeClient(isSynchronizable: isSynchronizable).write(Self.data, service: Self.service, account: "alice")

        let attributes = try #require(services.additions.first)
        let expectedAccessibility = isSynchronizable
            ? kSecAttrAccessibleAfterFirstUnlock
            : kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        #expect(attributes[kSecAttrAccessible as String] as? String == expectedAccessibility as String)
        #expect(attributes[kSecAttrSynchronizable as String] as? Bool == isSynchronizable)
        #expect(attributes[kSecValueData as String] as? Data == Self.data)
    }

    @Test("Adds an item that requires an unlocked device when asked to", arguments: [true, false])
    func addsItemRequiringUnlockedDevice(isSynchronizable: Bool) throws {
        services.answerUpdate(errSecItemNotFound)
        let client = SystemKeychainClient(
            accessGroup: nil,
            isSynchronizable: isSynchronizable,
            requiresUnlockedDevice: true,
            services: services
        )

        try client.write(Self.data, service: Self.service, account: "alice")

        let attributes = try #require(services.additions.first)
        let expectedAccessibility = isSynchronizable ? kSecAttrAccessibleWhenUnlocked : kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        #expect(attributes[kSecAttrAccessible as String] as? String == expectedAccessibility as String)
    }

    @Test("Reads one item by its account")
    func readsOneItem() throws {
        services.answerCopyMatching(status: errSecSuccess, result: Self.data as NSData)

        let data = try makeClient(accessGroup: "TEAMID.group.wallet").item(service: Self.service, account: "alice")

        let query = try #require(services.copyMatchingQueries.first)
        #expect(data == Self.data)
        #expect(query[kSecAttrAccount as String] as? String == "alice")
        #expect(query[kSecAttrService as String] as? String == Self.service)
        #expect(query[kSecAttrAccessGroup as String] as? String == "TEAMID.group.wallet")
        #expect(query[kSecMatchLimit as String] as? String == kSecMatchLimitOne as String)
        #expect(query[kSecReturnData as String] as? Bool == true)
    }

    @Test("Reads no item when the account has none")
    func readsNoItem() throws {
        services.answerCopyMatching(status: errSecItemNotFound)

        #expect(try makeClient().item(service: Self.service, account: "alice") == nil)
    }

    @Test("Surfaces an unreadable item or an unexpected status when reading one item")
    func surfacesSingleItemFailures() {
        services.answerCopyMatching(status: errSecSuccess, result: "not data" as NSString)
        #expect(throws: KeychainError.unexpectedItemData) {
            try makeClient().item(service: Self.service, account: "alice")
        }

        services.answerCopyMatching(status: errSecInteractionNotAllowed)
        #expect(throws: KeychainError.unexpectedStatus(errSecInteractionNotAllowed)) {
            try makeClient().item(service: Self.service, account: "alice")
        }
    }

    @Test("Updates the item when a concurrent writer added it first")
    func retriesUpdateAfterDuplicate() throws {
        services.answerUpdate(errSecItemNotFound, errSecSuccess)
        services.answerAdd(errSecDuplicateItem)

        try makeClient().write(Self.data, service: Self.service, account: "alice")

        #expect(services.updates.count == 2)
    }

    @Test(
        "Surfaces unexpected write statuses",
        arguments: [
            WriteOutcome(updates: [errSecInteractionNotAllowed], additions: [], expected: errSecInteractionNotAllowed),
            WriteOutcome(updates: [errSecItemNotFound], additions: [errSecMissingEntitlement], expected: errSecMissingEntitlement),
            WriteOutcome(updates: [errSecItemNotFound, errSecItemNotFound], additions: [errSecDuplicateItem], expected: errSecItemNotFound),
        ]
    )
    func surfacesWriteStatus(outcome: WriteOutcome) {
        services.answerUpdate(outcome.updates)
        services.answerAdd(outcome.additions)

        #expect(throws: KeychainError.unexpectedStatus(outcome.expected)) {
            try makeClient().write(Self.data, service: Self.service, account: "alice")
        }
    }

    @Test("Deletes one item or every item of the service")
    func deletesItems() throws {
        let client = makeClient()

        try client.delete(service: Self.service, account: "alice")
        try client.deleteAll(service: Self.service)

        #expect(services.deletions.map { $0[kSecAttrAccount as String] as? String } == ["alice", nil])
        #expect(services.deletions.allSatisfy { $0[kSecAttrService as String] as? String == Self.service })
    }

    @Test("Treats deleting a missing item as success")
    func ignoresMissingItemOnDelete() throws {
        services.answerDelete(errSecItemNotFound)

        try makeClient().delete(service: Self.service, account: "alice")
    }

    @Test("Surfaces unexpected delete statuses")
    func surfacesDeleteStatus() {
        services.answerDelete(errSecInteractionNotAllowed)

        #expect(throws: KeychainError.unexpectedStatus(errSecInteractionNotAllowed)) {
            try makeClient().deleteAll(service: Self.service)
        }
    }

    @Test("Describes Keychain errors for people")
    func describesErrors() {
        #expect(KeychainError.unexpectedStatus(errSecItemNotFound).localizedDescription.isEmpty == false)
        #expect(KeychainError.unexpectedItemData.localizedDescription.isEmpty == false)
    }

    private func makeClient(accessGroup: String? = nil, isSynchronizable: Bool = true) -> SystemKeychainClient {
        SystemKeychainClient(accessGroup: accessGroup, isSynchronizable: isSynchronizable, services: services)
    }
}

extension SystemKeychainClientTests {
    struct Fixture: @unchecked Sendable, CustomStringConvertible {
        let description: String
        let value: AnyObject?
    }

    struct WriteOutcome: Sendable, CustomStringConvertible {
        let updates: [OSStatus]
        let additions: [OSStatus]
        let expected: OSStatus

        var description: String {
            "update \(updates), add \(additions)"
        }
    }

    static let unexpectedResults: [Fixture] = [
        Fixture(description: "no result", value: nil),
        Fixture(description: "a single item", value: attributes(account: "alice") as NSDictionary),
        Fixture(description: "an item without data", value: [[kSecAttrAccount as String: "alice"]] as NSArray),
        Fixture(description: "an item without a creation date", value: [attributes(account: "alice", creationDate: nil)] as NSArray),
    ]

    private static func attributes(account: String, creationDate: Date? = Date()) -> [String: Any] {
        var attributes: [String: Any] = [
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
        ]
        attributes[kSecAttrCreationDate as String] = creationDate
        return attributes
    }
}
