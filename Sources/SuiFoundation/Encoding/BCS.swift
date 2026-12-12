/// Limits shared by the BCS encoder and decoder.
package enum BCS {
    /// The longest sequence BCS accepts, as defined by `MAX_SEQUENCE_LENGTH` in the reference implementation.
    package static let maximumSequenceLength = Int(Int32.max)
}
