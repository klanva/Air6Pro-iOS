import XCTest
@testable import BudsCore

final class BudsCoreTests: XCTestCase {

    func testBleHandshakeExactHexVectors() {
        XCTAssertEqual(
            OpoProtocol.hexString(of: OpoProtocol.bleHello),
            "AA 07 00 00 00 01 23 00 00 12"
        )
        XCTAssertEqual(
            OpoProtocol.hexString(of: OpoProtocol.bleRegister),
            "AA 0C 00 00 00 85 41 05 00 00 B5 50 A0 69"
        )
    }

    func testEncodeAndDecodeRoundTrip() {
        var proto = OpoProtocol(initialSequence: 7)
        let frame = proto.setAncCycleModes(mask: AncCycleMask.all.rawValue)

        // Header(9) + payload(3) = 12 bytes -> declaredLength = 10 (0x0A)
        XCTAssertEqual(frame.count, 12)
        XCTAssertEqual(frame[0], 0xAA)
        XCTAssertEqual(frame[1], 10)

        let decoded = OpoProtocol.decode(frame: frame)
        XCTAssertEqual(decoded?.command, .ancConfigSet)
        XCTAssertEqual(decoded?.sequence, 7)
        XCTAssertEqual(decoded?.payload, Data([2, 1, 11]))
        XCTAssertEqual(proto.sequence, 8)
    }

    func testDecodeCoalescedFrames() {
        var proto = OpoProtocol(initialSequence: 1)
        let frame1 = proto.batteryRequest()
        let frame2 = proto.firmwareRequest()
        var combined = Data()
        combined.append(frame1)
        combined.append(frame2)

        let packets = OpoProtocol.decodeFrames(from: combined)
        XCTAssertEqual(packets.count, 2)
        XCTAssertEqual(packets[0].command, .batteryRequest)
        XCTAssertEqual(packets[1].command, .firmwareRequest)
    }

    func testBatteryParsingWithChargingBitsAndZeroCase() {
        // payload: status=0, count=3, L=85|0x80 (charging), R=90, Case=0 (unavailable)
        let payload = Data([0x00, 0x03, 0x01, 0xD5, 0x02, 0x5A, 0x03, 0x80])
        let battery = OpoProtocol.parseBattery(payload: payload)
        XCTAssertEqual(battery?.left, 85)
        XCTAssertEqual(battery?.leftCharging, true)
        XCTAssertEqual(battery?.right, 90)
        XCTAssertEqual(battery?.rightCharging, false)
        XCTAssertNil(battery?.caseLevel)
        XCTAssertEqual(battery?.caseCharging, false)
    }

    func testAncExtendedAndCompactWireProfiles() {
        var proto = OpoProtocol()
        let dynamicFrame = proto.setNoiseMode(.anc, level: .dynamic, profile: .extendedAir6Pro)
        XCTAssertEqual(OpoProtocol.decode(frame: dynamicFrame)?.payload, Data([1, 1, 32]))

        let parsedDynamic = OpoProtocol.parseAncConfig(payload: Data([0, 1, 0, 32]), profile: .extendedAir6Pro)
        XCTAssertEqual(parsedDynamic.ancState, AncState(mode: .anc, level: .dynamic))
        XCTAssertNil(parsedDynamic.cycleMask)

        let parsedCycle = OpoProtocol.parseAncConfig(payload: Data([0, 2, 0, 11]), profile: .extendedAir6Pro)
        XCTAssertEqual(parsedCycle.cycleMask, 11)
        XCTAssertNil(parsedCycle.ancState)

        let compactOff = proto.setNoiseMode(.off, level: nil, profile: .compactBLE)
        XCTAssertEqual(OpoProtocol.decode(frame: compactOff)?.payload, Data([1, 1, 4]))
        let parsedCompact = OpoProtocol.parseAncConfig(payload: Data([0, 1, 0, 1]), profile: .compactBLE)
        XCTAssertEqual(parsedCompact.ancState, AncState(mode: .anc, level: nil))
    }

    func testAncCycleMaskEnforcesMinimumTwoModes() {
        var mask = AncCycleMask.all
        XCTAssertEqual(mask.rawValue, 11) // 1 | 2 | 8
        mask = mask.toggling(.off)!
        XCTAssertEqual(mask.rawValue, 10) // 2 | 8
        // Removing another would leave only 1 mode -> rejected
        XCTAssertNil(mask.toggling(.transparency))
        XCTAssertEqual(NoiseMode.anc.nextInCycle(mask: mask.rawValue), .transparency)
        XCTAssertEqual(NoiseMode.transparency.nextInCycle(mask: mask.rawValue), .anc)
    }

    func testMultipointEncodeAndParseWithMacByteReversal() {
        var proto = OpoProtocol()
        guard let cmd = proto.setMultipointDevice(mac: "AA:BB:CC:DD:EE:FF", connect: true) else {
            return XCTFail("Expected valid multipoint packet")
        }
        let decoded = OpoProtocol.decode(frame: cmd)
        XCTAssertEqual(decoded?.command, .multipointDevicesSet)
        XCTAssertEqual(decoded?.payload, Data([0x01, 0xFF, 0xEE, 0xDD, 0xCC, 0xBB, 0xAA, 0x01]))

        // Build response with 2 devices: iPhone (connected, flags=0x02) and PC (disconnected, flags=0x00)
        var resp: [UInt8] = [0x00, 0x02]
        // Device 1: MAC 11:22:33:44:55:66 -> reversed 66 55 44 33 22 11
        let name1 = Array("iPhone 13 mini".utf8)
        resp.append(contentsOf: [0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0x00, 0x02, 0x00, UInt8(name1.count)])
        resp.append(contentsOf: name1)
        // Device 2: MAC AA:BB:CC:DD:EE:FF -> reversed FF EE DD CC BB AA
        let name2 = Array("DESKTOP-PC".utf8)
        resp.append(contentsOf: [0xFF, 0xEE, 0xDD, 0xCC, 0xBB, 0xAA, 0x00, 0x00, 0x00, UInt8(name2.count)])
        resp.append(contentsOf: name2)

        let devices = OpoProtocol.parseMultipointDevices(payload: Data(resp))
        XCTAssertEqual(devices.count, 2)
        XCTAssertEqual(devices[0], MultipointDevice(mac: "11:22:33:44:55:66", name: "iPhone 13 mini", isConnected: true))
        XCTAssertEqual(devices[1], MultipointDevice(mac: "AA:BB:CC:DD:EE:FF", name: "DESKTOP-PC", isConnected: false))
    }

    func testTouchConfigEncodeAndParse() {
        var proto = OpoProtocol()
        let packet = proto.setTouchConfig(side: .left, gesture: .hold, action: .noiseControl)
        XCTAssertEqual(
            OpoProtocol.decode(frame: packet)?.payload,
            Data([1, 1, 0x01, 0x04, 8])
        )

        // Response: status=0, count=2 -> Left doubleTap=previous, Right doubleTap=next, Both hold=noiseControl
        let response = Data([
            0x00, 0x03,
            1, 0x01, 0x02, 5,
            2, 0x01, 0x02, 6,
            4, 0x01, 0x04, 8
        ])
        let parsed = OpoProtocol.parseTouchConfig(payload: response)
        XCTAssertEqual(parsed[.doubleTap], TouchBindingPair(left: .previous, right: .next))
        XCTAssertEqual(parsed[.hold], TouchBindingPair(left: .noiseControl, right: .noiseControl))
    }

    func testWearStatusAndTelemetryPushParsing() {
        let wearPayload = Data([0x00, 0x02, 0x01, 0x03, 0x02, 0x00])
        let wear = OpoProtocol.parseWearStatus(payload: wearPayload)
        XCTAssertEqual(wear?.left, .inEar)
        XCTAssertEqual(wear?.right, .inCase)

        let telemetryAnc = OpoProtocol.parseTelemetry(payload: Data([0x03, 0x01, 0x00, 16]))
        XCTAssertEqual(telemetryAnc.ancState, AncState(mode: .anc, level: .normal))

        let telemetryBat = OpoProtocol.parseTelemetry(payload: Data([0x01, 0x03, 0x01, 80, 0x02, 75, 0x03, 50]))
        XCTAssertEqual(telemetryBat.battery?.left, 80)
        XCTAssertEqual(telemetryBat.battery?.right, 75)
        XCTAssertEqual(telemetryBat.battery?.caseLevel, 50)
    }

    func testMiscConfigAndFirmwareParsing() {
        let misc = OpoProtocol.parseMiscConfig(payload: Data([0x00, 0x03, 6, 1, 17, 1, 27, 0]))
        XCTAssertEqual(misc[OpoMiscKey.gameMode.rawValue], 1)
        XCTAssertEqual(misc[OpoMiscKey.multipoint.rawValue], 1)
        XCTAssertEqual(misc[OpoMiscKey.spatialAudio.rawValue], 0)

        let fwBytes = [UInt8]([0x00, 0x00]) + Array("1,2,1.1.0.142,2,1,0.5\0".utf8)
        XCTAssertEqual(OpoProtocol.parseFirmware(payload: Data(fwBytes)), "1.1.0.142")
    }

    func testAir6ProDeviceMatchingAndDeepLinks() {
        XCTAssertTrue(OpoUUIDs.matchesAir6ProName("realme Buds Air 6 Pro"))
        XCTAssertTrue(OpoUUIDs.matchesAir6ProName("Buds Air6 Pro"))
        XCTAssertFalse(OpoUUIDs.matchesAir6ProName("AirPods Pro"))

        XCTAssertEqual(Air6ProDeepLink(url: URL(string: "air6pro://anc")!), .setNoiseMode(.anc))
        XCTAssertEqual(Air6ProDeepLink(url: URL(string: "air6pro://cycle")!), .cycleNoiseMode)
        XCTAssertEqual(Air6ProDeepLink(url: URL(string: "air6pro://find")!), .findBuds)
    }

    func testSharedSnapshotAndPendingCommandQueue() {
        let suite = UserDefaults(suiteName: "test.air6pro.\(UUID().uuidString)")!
        let store = Air6ProSharedStore(userDefaults: suite)

        let initial = SharedBudsSnapshot(from: .previewSample())
        store.saveSnapshot(initial)
        XCTAssertEqual(store.loadSnapshot()?.leftBattery, 92)

        _ = store.enqueueCommand(.cycleNoiseMode)
        let optimistic = store.applyOptimisticUpdate(for: .cycleNoiseMode)
        XCTAssertEqual(optimistic.noiseMode, .transparency)

        let consumed = store.consumePendingCommand()
        XCTAssertEqual(consumed?.action, .cycleNoiseMode)
        XCTAssertNil(store.consumePendingCommand())
    }

    func testBatteryLowAndFullChargeNotifications() {
        let initial = BatteryState(left: 50, right: 60, caseLevel: 80, leftCharging: false, rightCharging: false, caseCharging: false)
        let lowLeft = BatteryState(left: 18, right: 55, caseLevel: 80, leftCharging: false, rightCharging: false, caseCharging: false)

        let first = BudsNotificationEngine.evaluateBatteryTransition(
            previous: initial,
            current: lowLeft,
            alertState: BudsBatteryAlertState()
        )
        XCTAssertEqual(first.notifications.count, 1)
        XCTAssertEqual(first.notifications[0].title, "Левый наушник · 18%")

        // Repeating low reading does not spam
        let second = BudsNotificationEngine.evaluateBatteryTransition(
            previous: lowLeft,
            current: BatteryState(left: 15, right: 52, caseLevel: 80, leftCharging: false, rightCharging: false, caseCharging: false),
            alertState: first.state
        )
        XCTAssertTrue(second.notifications.isEmpty)

        // Case transitions from charging 95% -> 100%
        let charging = BatteryState(left: 100, right: 100, caseLevel: 95, leftCharging: true, rightCharging: true, caseCharging: true)
        let full = BatteryState(left: 100, right: 100, caseLevel: 100, leftCharging: false, rightCharging: false, caseCharging: true)
        let third = BudsNotificationEngine.evaluateBatteryTransition(
            previous: charging,
            current: full,
            alertState: second.state
        )
        XCTAssertEqual(third.notifications.count, 1)
        XCTAssertEqual(third.notifications[0].title, "Кейс заряжен · 100%")
    }
}
