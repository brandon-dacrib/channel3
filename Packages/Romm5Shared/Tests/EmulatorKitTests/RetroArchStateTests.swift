@testable import EmulatorKit
import Foundation
import Testing

/// Pins the RASTATE container codec against the real layout observed in a RomM
/// state file (magic "RASTATE"+version, a "MEM " block holding the raw
/// serialize blob, 8-byte-aligned, then an empty "END " block).
struct RetroArchStateTests {
    @Test func unwrapExtractsTheMemoryBlockFromAContainer() {
        // Hand-build the exact structure RomM/EmulatorJS produce for a payload
        // whose length (10) is not a multiple of 8, forcing alignment padding.
        let payload = Data((0..<10).map { UInt8($0) })
        var container = Data("RASTATE".utf8)
        container.append(0x01)
        container.append(Data("MEM ".utf8))
        container.append(contentsOf: [10, 0, 0, 0]) // int32LE size
        container.append(payload)
        container.append(contentsOf: [0, 0]) // pad 18 -> 24 (next 8-boundary)
        container.append(Data("END ".utf8))
        container.append(contentsOf: [0, 0, 0, 0])

        #expect(RetroArchState.isContainer(container))
        #expect(RetroArchState.serializedState(fromContainer: container) == payload)
    }

    @Test func wrapRoundTripsAndMatchesTheExpectedLayout() {
        // 13726 is the MEM size seen in a real RomM fceumm state; the container
        // must come out to 13752 bytes, exactly as RomM stored it.
        let memory = Data(repeating: 0xAB, count: 13726)
        let container = RetroArchState.container(wrappingSerializedState: memory)

        #expect(container.count == 13752)
        #expect(container.prefix(7) == Data("RASTATE".utf8))
        #expect(RetroArchState.serializedState(fromContainer: container) == memory)
    }

    @Test func rawStateIsPassedThroughWhenNotAContainer() {
        let raw = Data([0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08])
        #expect(RetroArchState.isContainer(raw) == false)
        #expect(RetroArchState.serializedState(fromContainer: raw) == nil)
        #expect(RetroArchState.rawSerializedState(from: raw) == raw)
    }
}
