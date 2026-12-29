@testable import KSPlayer
import Libavcodec
import XCTest

class RecordParametersTest: XCTestCase {
    private func length(_ bytes: [UInt8], _ codecID: AVCodecID) -> Int {
        bytes.withUnsafeBufferPointer { parameterSetsLength($0, codecID: codecID) }
    }

    func testParameterSetsBeforeFirstPicture() {
        let h264: [UInt8] = [0, 0, 0, 1, 0x67, 0x42, 0, 0x32, 0, 0, 0, 1, 0x68, 0xCE, 0, 0, 0, 1, 0x65, 0x88, 0x84]
        XCTAssertEqual(length(h264, AV_CODEC_ID_H264), 14)
        let short: [UInt8] = [0, 0, 1, 0x67, 0x42, 0, 0, 1, 0x65, 0x88]
        XCTAssertEqual(length(short, AV_CODEC_ID_H264), 5)
        let hevc: [UInt8] = [0, 0, 0, 1, 0x40, 1, 0, 0, 0, 1, 0x42, 1, 0, 0, 0, 1, 0x44, 1, 0, 0, 0, 1, 0x26, 1, 0xAF]
        XCTAssertEqual(length(hevc, AV_CODEC_ID_HEVC), 18)
    }

    func testNothingUsable() {
        XCTAssertEqual(length([0, 0, 0, 1, 0x65, 0x88, 0x84], AV_CODEC_ID_H264), 0)
        XCTAssertEqual(length([0, 0, 0, 1, 0x67, 0x42], AV_CODEC_ID_H264), 0)
        XCTAssertEqual(length([], AV_CODEC_ID_H264), 0)
        XCTAssertEqual(length([0, 0, 0, 1, 0x67, 0, 0, 1, 0x65], AV_CODEC_ID_AV1), 0)
    }
}
