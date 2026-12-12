import Foundation

extension Data {
    /// Returns a copy with the byte at `offset` from the start replaced.
    public func replacingByte(at offset: Int, with byte: UInt8) -> Data {
        var copy = Data(self)
        copy[copy.startIndex + offset] = byte
        return copy
    }
}
