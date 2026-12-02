import Foundation
import AVFoundation
import CoreMedia
import AudioToolbox
import SwiftSignalKit
import TelegramCore
import AccountContext
import SaveToCameraRoll
import OpusBinding
import AudioWaveform

/// Converts a music file to a voice message. Emits nil when it cannot be
/// decoded. (The encoder is ported from Donutgram, GPL.)
func ayuAudioToVoice(context: AccountContext, reference: AnyMediaReference) -> Signal<TelegramMediaFile?, NoError> {
    guard let file = reference.media as? TelegramMediaFile else {
        return .single(nil)
    }
    // Cached files have no extension, which AVFoundation needs as a format hint.
    let fallbackExtensions = ["audio/mpeg": "mp3", "audio/mp3": "mp3", "audio/mp4": "m4a", "audio/x-m4a": "m4a", "audio/flac": "flac", "audio/x-flac": "flac", "audio/wav": "wav", "audio/x-wav": "wav", "audio/aac": "aac"]
    var fileExtension = ((file.fileName ?? "") as NSString).pathExtension.lowercased()
    if fileExtension.isEmpty {
        fileExtension = fallbackExtensions[file.mimeType.lowercased()] ?? "mp3"
    }
    let pathExtension = fileExtension
    let path = fetchMediaData(context: context, userLocation: .other, mediaReference: reference)
    |> mapToSignal { state, _ -> Signal<String, NoError> in
        if case let .data(data) = state, data.isComplete {
            return .single(data.path)
        }
        return .complete()
    }
    |> take(1)
    return path
    |> mapToSignal { path -> Signal<TelegramMediaFile?, NoError> in
        return Signal { subscriber in
            let cancelled = Atomic<Bool>(value: false)
            DispatchQueue.global(qos: .userInitiated).async {
                let temporaryPath = NSTemporaryDirectory() + "ayu-voice-\(Int64.random(in: 0 ... Int64.max)).\(pathExtension)"
                let didCopy = (try? FileManager.default.copyItem(atPath: path, toPath: temporaryPath)) != nil
                let result = autoreleasepool { ayuEncodeVoice(path: didCopy ? temporaryPath : path, cancelled: cancelled) }
                if didCopy {
                    try? FileManager.default.removeItem(atPath: temporaryPath)
                }
                if cancelled.with({ $0 }) {
                    return
                }
                guard let result else {
                    subscriber.putNext(nil)
                    subscriber.putCompletion()
                    return
                }
                let id = Int64.random(in: Int64.min ... Int64.max)
                let resource = LocalFileMediaResource(fileId: id)
                context.engine.resources.storeResourceData(id: EngineMediaResource.Id(resource.id), data: result.data)
                subscriber.putNext(TelegramMediaFile(fileId: EngineMedia.Id(namespace: Namespaces.Media.LocalFile, id: id), partialReference: nil, resource: resource, previewRepresentations: [], videoThumbnails: [], immediateThumbnailData: nil, mimeType: "audio/ogg", size: Int64(result.data.count), attributes: [.Audio(isVoice: true, duration: result.duration, title: nil, performer: nil, waveform: result.waveform)], alternativeRepresentations: []))
                subscriber.putCompletion()
            }
            return ActionDisposable {
                let _ = cancelled.swap(true)
            }
        }
    }
}

private func ayuEncodeVoice(path: String, cancelled: Atomic<Bool>) -> (data: Data, duration: Int, waveform: Data)? {
    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    guard let track = asset.tracks(withMediaType: .audio).first, let reader = try? AVAssetReader(asset: asset) else { return nil }
    let output = AVAssetReaderAudioMixOutput(audioTracks: [track], audioSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false
    ])
    guard reader.canAdd(output) else { return nil }
    reader.add(output)
    guard reader.startReading() else { return nil }
    defer { reader.cancelReading() }
    let writer = TGOggOpusWriter()
    let dataItem = TGDataItem()
    guard writer.begin(with: dataItem) else { return nil }

    // The native Ogg writer expects 48 kHz mono PCM in 960-sample (20 ms) packets.
    let packetSize = 1920
    var pending = Data()
    var totalBytes = 0
    var peaks: [Int] = []
    func writePacket(_ packet: inout Data) -> Bool {
        var peak = 0
        packet.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            for index in stride(from: 0, to: bytes.count - 1, by: 2) {
                let sample = Int16(bitPattern: UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8)
                peak = max(peak, abs(Int(sample)))
            }
        }
        peaks.append(peak)
        return packet.withUnsafeMutableBytes { bytes in
            writer.writeFrame(bytes.baseAddress?.assumingMemoryBound(to: UInt8.self), frameByteCount: UInt(bytes.count))
        }
    }
    while reader.status == .reading {
        if cancelled.with({ $0 }) { return nil }
        let chunk: Data? = autoreleasepool {
            guard let sample = output.copyNextSampleBuffer() else { return nil }
            // Use the audio buffers, as the native recording tone decoder does. A decoded
            // audio CMSampleBuffer need not expose a CMBlockBuffer via GetDataBuffer.
            var audioBuffers = AudioBufferList()
            var retainedBlockBuffer: CMBlockBuffer?
            let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sample, bufferListSizeNeededOut: nil, bufferListOut: &audioBuffers, bufferListSize: MemoryLayout<AudioBufferList>.size, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment, blockBufferOut: &retainedBlockBuffer)
            guard status == noErr, audioBuffers.mNumberBuffers == 1 else { return nil }
            let count = CMSampleBufferGetNumSamples(sample) * MemoryLayout<Int16>.size
            guard count > 0 else { return Data() }
            guard let bytes = audioBuffers.mBuffers.mData, Int(audioBuffers.mBuffers.mDataByteSize) >= count else { return nil }
            // Keep the retained buffer alive until its PCM bytes have been copied.
            return withExtendedLifetime(retainedBlockBuffer) { Data(bytes: bytes, count: count) }
        }
        guard let chunk else { break }
        totalBytes += chunk.count
        pending.append(chunk)
        var consumed = 0
        while pending.count - consumed >= packetSize {
            if cancelled.with({ $0 }) { return nil }
            var packet = pending.subdata(in: consumed ..< consumed + packetSize)
            guard writePacket(&packet) else { return nil }
            consumed += packetSize
        }
        if consumed != 0 { pending.removeSubrange(0 ..< consumed) }
    }
    guard reader.status == .completed, totalBytes > 0 else { return nil }
    if !pending.isEmpty {
        pending.append(Data(count: packetSize - pending.count))
        guard writePacket(&pending) else { return nil }
    }
    guard writer.writeFrame(nil, frameByteCount: 0), let data = dataItem.data(), !data.isEmpty else { return nil }
    let peak = max(2500, peaks.max() ?? 0)
    var samples = Data(count: 100 * MemoryLayout<Int16>.size)
    samples.withUnsafeMutableBytes { bytes in
        let values = bytes.bindMemory(to: Int16.self)
        for index in 0 ..< 100 {
            let start = index * peaks.count / 100
            let end = min(peaks.count, max(start + 1, (index + 1) * peaks.count / 100))
            values[index] = Int16(min(31, (peaks[start ..< end].max() ?? 0) * 31 / peak))
        }
    }
    let waveform = AudioWaveform(samples: samples, peak: 31).makeBitstream()
    return (data, Int(ceil(Double(totalBytes) / 96000.0)), waveform)
}
