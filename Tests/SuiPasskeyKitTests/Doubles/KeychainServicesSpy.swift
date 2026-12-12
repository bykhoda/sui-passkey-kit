import Foundation
import os
@testable import SuiPasskeyKit

/// Answers Keychain Services calls with scripted statuses and records every query it receives.
final class KeychainServicesSpy: KeychainServices, @unchecked Sendable {
    enum Call {
        case copyMatching([String: Any])
        case add([String: Any])
        case update([String: Any], attributes: [String: Any])
        case delete([String: Any])
    }

    private struct State {
        var copyMatchingResult: (status: OSStatus, result: AnyObject?) = (errSecItemNotFound, nil)
        var addStatuses: [OSStatus] = []
        var updateStatuses: [OSStatus] = []
        var deleteStatus: OSStatus = errSecSuccess
        var calls: [Call] = []
    }

    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    var calls: [Call] {
        state.withLockUnchecked { $0.calls }
    }

    var copyMatchingQueries: [[String: Any]] {
        calls.compactMap { call in
            guard case .copyMatching(let query) = call else {
                return nil
            }
            return query
        }
    }

    var additions: [[String: Any]] {
        calls.compactMap { call in
            guard case .add(let attributes) = call else {
                return nil
            }
            return attributes
        }
    }

    var updates: [(query: [String: Any], attributes: [String: Any])] {
        calls.compactMap { call in
            guard case .update(let query, let attributes) = call else {
                return nil
            }
            return (query, attributes)
        }
    }

    var deletions: [[String: Any]] {
        calls.compactMap { call in
            guard case .delete(let query) = call else {
                return nil
            }
            return query
        }
    }

    func answerCopyMatching(status: OSStatus, result: AnyObject? = nil) {
        state.withLockUnchecked { $0.copyMatchingResult = (status, result) }
    }

    func answerAdd(_ statuses: OSStatus...) {
        answerAdd(statuses)
    }

    func answerAdd(_ statuses: [OSStatus]) {
        state.withLockUnchecked { $0.addStatuses = statuses }
    }

    func answerUpdate(_ statuses: OSStatus...) {
        answerUpdate(statuses)
    }

    func answerUpdate(_ statuses: [OSStatus]) {
        state.withLockUnchecked { $0.updateStatuses = statuses }
    }

    func answerDelete(_ status: OSStatus) {
        state.withLockUnchecked { $0.deleteStatus = status }
    }

    func copyMatching(_ query: [String: Any]) -> (status: OSStatus, result: AnyObject?) {
        state.withLockUnchecked { state in
            state.calls.append(.copyMatching(query))
            return state.copyMatchingResult
        }
    }

    func add(_ attributes: [String: Any]) -> OSStatus {
        state.withLockUnchecked { state in
            state.calls.append(.add(attributes))
            return state.addStatuses.isEmpty ? errSecSuccess : state.addStatuses.removeFirst()
        }
    }

    func update(_ query: [String: Any], with attributes: [String: Any]) -> OSStatus {
        state.withLockUnchecked { state in
            state.calls.append(.update(query, attributes: attributes))
            return state.updateStatuses.isEmpty ? errSecSuccess : state.updateStatuses.removeFirst()
        }
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        state.withLockUnchecked { state in
            state.calls.append(.delete(query))
            return state.deleteStatus
        }
    }
}
