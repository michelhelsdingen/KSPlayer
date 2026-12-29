//
//  RecordParameters.swift
//  KSPlayer
//

import FFmpegKit
import Libavcodec
import Libavutil

extension UnsafeMutablePointer where Pointee == AVCodecParameters {
    /// Bij een kort vooronderzoek van de stream zijn de beeldmaat of de codecinstellingen soms nog
    /// niet bekend: het eerste keyframe van een scherpe camera is groter dan `probesize`. Een mp4
    /// kan niet zonder, dus haal ze alsnog uit het keyframe zelf.
    func completeVideoParameters(from keyframe: UnsafeMutablePointer<AVPacket>) {
        guard let data = keyframe.pointee.data, keyframe.pointee.size > 0 else { return }
        if pointee.extradata_size <= 0 {
            let count = parameterSetsLength(UnsafeBufferPointer(start: data, count: Int(keyframe.pointee.size)), codecID: pointee.codec_id)
            if count > 0, let extradata = av_mallocz(count + Int(AV_INPUT_BUFFER_PADDING_SIZE)) {
                memcpy(extradata, data, count)
                pointee.extradata = extradata.assumingMemoryBound(to: UInt8.self)
                pointee.extradata_size = Int32(count)
            }
        }
        guard pointee.width <= 0 || pointee.height <= 0,
              let parser = av_parser_init(Int32(bitPattern: pointee.codec_id.rawValue)) else { return }
        defer { av_parser_close(parser) }
        var context = avcodec_alloc_context3(nil)
        defer { avcodec_free_context(&context) }
        guard let context, avcodec_parameters_to_context(context, self) >= 0 else { return }
        parser.pointee.flags |= PARSER_FLAG_COMPLETE_FRAMES
        var output: UnsafeMutablePointer<UInt8>?
        var outputSize = Int32(0)
        _ = av_parser_parse2(parser, context, &output, &outputSize, data, keyframe.pointee.size, keyframe.pointee.pts, keyframe.pointee.dts, 0)
        let width = parser.pointee.width > 0 ? parser.pointee.width : context.pointee.width
        let height = parser.pointee.height > 0 ? parser.pointee.height : context.pointee.height
        if width > 0, height > 0 {
            pointee.width = width
            pointee.height = height
        }
    }
}

/// Aantal bytes vóór het eerste echte beeld in een keyframe met startcodes: de SPS en PPS, en bij
/// H.265 ook de VPS. Nul als ze er niet in zitten.
func parameterSetsLength(_ bytes: UnsafeBufferPointer<UInt8>, codecID: AVCodecID) -> Int {
    guard codecID == AV_CODEC_ID_H264 || codecID == AV_CODEC_ID_HEVC else { return 0 }
    var hasParameterSet = false
    var index = 0
    while index + 3 < bytes.count {
        guard bytes[index] == 0, bytes[index + 1] == 0, bytes[index + 2] == 1 else {
            index += 1
            continue
        }
        let header = bytes[index + 3]
        let type = codecID == AV_CODEC_ID_H264 ? header & 0x1F : header >> 1 & 0x3F
        if codecID == AV_CODEC_ID_H264 ? (1 ... 5).contains(type) : type < 32 {
            guard hasParameterSet else { return 0 }
            return index > 0 && bytes[index - 1] == 0 ? index - 1 : index
        }
        hasParameterSet = hasParameterSet || (codecID == AV_CODEC_ID_H264 ? type == 7 : type == 33)
        index += 4
    }
    return 0
}
