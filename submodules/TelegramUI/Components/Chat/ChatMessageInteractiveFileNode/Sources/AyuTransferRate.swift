import Foundation

/// Smoothed transfer speed, from how many bytes have arrived at which time.
struct AyuTransferRate {
    private var previousTimestamp: Double?
    private var previousBytes: Int64 = 0
    private var rate: Double?

    /// Bytes per second, or nil until there are two samples.
    mutating func update(bytes: Int64, timestamp: Double) -> Int64? {
        guard let previousTimestamp = self.previousTimestamp, bytes >= self.previousBytes, timestamp - previousTimestamp < 10.0 else {
            self.previousTimestamp = timestamp
            self.previousBytes = bytes
            self.rate = nil
            return nil
        }
        let elapsed = timestamp - previousTimestamp
        if elapsed >= 0.2 && bytes > self.previousBytes {
            let sample = Double(bytes - self.previousBytes) / elapsed
            self.rate = self.rate.map { $0 * 0.4 + sample * 0.6 } ?? sample
            self.previousTimestamp = timestamp
            self.previousBytes = bytes
        }
        return self.rate.map { Int64($0) }
    }
}
