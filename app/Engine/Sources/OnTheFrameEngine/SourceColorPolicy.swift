import AVFoundation
import CoreMedia
import Foundation

/// Task 251 — owner-approved SDR colour policy (2026-12-09), applied by `CompositionPlanner` to Preview and both Export paths.
///
/// - Output: every planned video composition is rendered by `ProductFrameCompositor` into BT.709 (primaries, transfer function and
///   Y'CbCr matrix), with actual conversion through the existing `SourceColorNormalizer` (Core Image colour management; owner approval
///   2026-12-09: full primaries conversion, SMPTE-C and EBU 3213 → BT.709). Task 251 measurements showed that the built-in compositor,
///   even with BT.709 colour properties on the video composition, passes SMPTE-C/BT.601 code values through unconverted in one-lane
///   compositions (both export paths then tagged them BT.709) and converts only the matrix in two-lane compositions.
/// - Source interpretation, per property (primaries, transfer function, matrix are never derived from one another):
///   1. a value declared in the track's format description (container `colr`/sample-entry metadata as CoreMedia reports it) wins;
///   2. otherwise a value declared in the coded bitstream (H.264 SPS / HEVC VPS-SPS VUI, parsed by CoreMedia from the parameter sets);
///   3. otherwise the approved fallback, by size class of the coded picture:
///      - SD (longer coded side < 1280 AND shorter coded side < 720): matrix BT.601; primaries SMPTE-C (525-line) — EBU 3213 (625-line)
///        when the shorter coded side is 576 or 288; transfer function BT.709 (the BT.601 / SMPTE 170M curve has the same CoreMedia value);
///      - HD and larger (longer coded side ≥ 1280 OR shorter coded side ≥ 720): BT.709 primaries, transfer function and matrix.
///   Range is not inferred here: the decoder's video/full-range signalling is used as is (a missing flag means video range in H.264/HEVC);
///   the compositor receives video-range 4:2:0 frames.
/// - Transfer function: the normalizer uses the Apple video convention (HDTV/Composite NTSC profiles, gamma ≈ 1.961), not the formal
///   BT.709 OETF. That convention is EXPERIMENTAL and owner decision D2 stays OPEN; the primaries conversion result depends on it.
/// - Inferred values are applied with `AVMutableCompositionTrack.replaceFormatDescription` on the composition's own track (the source
///   file and its asset track are never modified). Declared values are never replaced.
/// - Sources whose interpreted colour is outside SDR BT.601/BT.709 (e.g. BT.2020, PQ, HLG; out of the task 251 scope) keep the built-in
///   compositor with BT.709 colour properties for the whole plan (AVFoundation converts as it sees fit; not verified).
public enum SourceColorPolicy {
    public enum SizeClass: String, Sendable { case sd, hd }
    public enum Origin: String, Sendable { case formatDescription, bitstream, inferred }
    public struct Property: Equatable, Sendable, CustomStringConvertible {
        public let value: String
        public let origin: Origin
        public var description: String { "\(value) (\(origin.rawValue))" }
    }
    public struct Interpretation: Equatable, Sendable, CustomStringConvertible {
        public let width: Int, height: Int
        public let sizeClass: SizeClass
        public let primaries: Property, transfer: Property, matrix: Property
        /// declared full-range flag (format description or bitstream); nil = not signalled (video range)
        public let fullRange: Bool?
        public var needsReplacement: Bool { [primaries, transfer, matrix].contains { $0.origin != .formatDescription } }
        public var description: String {
            "\(width)x\(height) \(sizeClass.rawValue) primaries \(primaries) transfer \(transfer) matrix \(matrix) fullRange \(fullRange.map { "\($0)" } ?? "unsignalled")"
        }
    }

    static let primariesKey = kCMFormatDescriptionExtension_ColorPrimaries as String
    static let transferKey = kCMFormatDescriptionExtension_TransferFunction as String
    static let matrixKey = kCMFormatDescriptionExtension_YCbCrMatrix as String
    static let fullRangeKey = kCMFormatDescriptionExtension_FullRangeVideo as String

    /// SD / HD boundary on the coded picture size, independent of orientation (a 720×1280 portrait picture is HD, 480×640 is SD).
    public static func sizeClass(width: Int, height: Int) -> SizeClass { (max(width, height) >= 1280 || min(width, height) >= 720) ? .hd : .sd }

    public static func fallback(width: Int, height: Int) -> (primaries: String, transfer: String, matrix: String) {
        switch sizeClass(width: width, height: height) {
        case .hd:
            return (kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String, kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String,
                    kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String)
        case .sd:
            let p625 = min(width, height) == 576 || min(width, height) == 288
            return ((p625 ? kCMFormatDescriptionColorPrimaries_EBU_3213 : kCMFormatDescriptionColorPrimaries_SMPTE_C) as String,
                    kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String, kCMFormatDescriptionYCbCrMatrix_ITU_R_601_4 as String)
        }
    }

    /// Colour extensions CoreMedia derives from the coded parameter sets alone (H.264 / HEVC), independent of container metadata.
    static func bitstreamExtensions(_ fd: CMFormatDescription) -> [String: Any] {
        let sub = CMFormatDescriptionGetMediaSubType(fd)
        var sets: [Data] = []
        var made: CMFormatDescription?
        func collect(_ get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>) -> OSStatus) -> Bool {
            var count = 0, size = 0
            var ptr: UnsafePointer<UInt8>?
            guard get(0, &ptr, &size, &count) == noErr, count > 0 else { return false }
            for i in 0..<count {
                var one: UnsafePointer<UInt8>?, s = 0
                guard get(i, &one, &s, &count) == noErr, let bytes = one else { return false }
                sets.append(Data(bytes: bytes, count: s))
            }
            return true
        }
        func create(_ make: (UnsafePointer<UnsafePointer<UInt8>>, UnsafePointer<Int>) -> OSStatus) {
            let copies = sets.map { [UInt8]($0) }
            let buffers = copies.map { c -> UnsafeMutablePointer<UInt8> in let b = UnsafeMutablePointer<UInt8>.allocate(capacity: max(1, c.count)); b.initialize(from: c, count: c.count); return b }
            defer { buffers.forEach { $0.deallocate() } }
            let pointers = buffers.map { UnsafePointer($0) }
            let sizes = copies.map(\.count)
            _ = pointers.withUnsafeBufferPointer { pp in sizes.withUnsafeBufferPointer { ss in make(pp.baseAddress!, ss.baseAddress!) } }
        }
        switch sub {
        case kCMVideoCodecType_H264:
            guard collect({ CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fd, parameterSetIndex: $0, parameterSetPointerOut: $1, parameterSetSizeOut: $2, parameterSetCountOut: $3, nalUnitHeaderLengthOut: nil) }) else { return [:] }
            create { CMVideoFormatDescriptionCreateFromH264ParameterSets(allocator: nil, parameterSetCount: sets.count, parameterSetPointers: $0, parameterSetSizes: $1, nalUnitHeaderLength: 4, formatDescriptionOut: &made) }
        case kCMVideoCodecType_HEVC:
            guard collect({ CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fd, parameterSetIndex: $0, parameterSetPointerOut: $1, parameterSetSizeOut: $2, parameterSetCountOut: $3, nalUnitHeaderLengthOut: nil) }) else { return [:] }
            create { CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: nil, parameterSetCount: sets.count, parameterSetPointers: $0, parameterSetSizes: $1, nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &made) }
        default:
            return [:]
        }
        return (made.flatMap { CMFormatDescriptionGetExtensions($0) as? [String: Any] }) ?? [:]
    }

    public static func interpret(_ fd: CMFormatDescription) -> Interpretation {
        let dims = CMVideoFormatDescriptionGetDimensions(fd)
        let w = Int(dims.width), h = Int(dims.height)
        let ext = (CMFormatDescriptionGetExtensions(fd) as? [String: Any]) ?? [:]
        let bits = bitstreamExtensions(fd)
        let fb = fallback(width: w, height: h)
        func pick(_ key: String, _ fallbackValue: String) -> Property {
            if let v = ext[key] as? String { return Property(value: v, origin: .formatDescription) }
            if let v = bits[key] as? String { return Property(value: v, origin: .bitstream) }
            return Property(value: fallbackValue, origin: .inferred)
        }
        let range = (ext[fullRangeKey] as? Bool) ?? (bits[fullRangeKey] as? Bool)
        return Interpretation(width: w, height: h, sizeClass: sizeClass(width: w, height: h), primaries: pick(primariesKey, fb.primaries),
                              transfer: pick(transferKey, fb.transfer), matrix: pick(matrixKey, fb.matrix), fullRange: range)
    }

    /// A copy of `fd` carrying the interpreted colour (declared values kept, missing ones filled), or nil when nothing is missing.
    /// Verbatim sample-entry extensions are removed from the copy (AVFoundation ignores changes otherwise; see replaceFormatDescription).
    public static func taggedReplacement(_ fd: CMFormatDescription) -> CMFormatDescription? {
        let i = interpret(fd)
        guard i.needsReplacement else { return nil }
        var ext = (CMFormatDescriptionGetExtensions(fd) as? [String: Any]) ?? [:]
        ext.removeValue(forKey: kCMFormatDescriptionExtension_VerbatimSampleDescription as String)
        ext.removeValue(forKey: kCMFormatDescriptionExtension_VerbatimISOSampleEntry as String)
        ext[primariesKey] = i.primaries.value
        ext[transferKey] = i.transfer.value
        ext[matrixKey] = i.matrix.value
        if let r = i.fullRange, ext[fullRangeKey] == nil { ext[fullRangeKey] = r }
        let dims = CMVideoFormatDescriptionGetDimensions(fd)
        var out: CMFormatDescription?
        guard CMVideoFormatDescriptionCreate(allocator: nil, codecType: CMFormatDescriptionGetMediaSubType(fd), width: dims.width, height: dims.height,
                                             extensions: ext as CFDictionary, formatDescriptionOut: &out) == noErr else { return nil }
        return out
    }

    /// Why a source (or plan) stays outside the SDR normalizer route.
    struct Outside: Error, Equatable, CustomStringConvertible { let text: String; init(_ t: String) { text = t }; var description: String { text } }

    /// The normalizer declaration of one source format description under this policy, or why it is outside the SDR normalizer.
    static func declaration(_ fd: CMFormatDescription) -> Result<SourceColorDeclaration, Outside> {
        let i = interpret(fd)
        guard let p = SourceColorDeclaration.Primaries(rawValue: i.primaries.value) else { return .failure(Outside("primaries \(i.primaries)")) }
        guard let t = SourceColorDeclaration.Transfer(rawValue: i.transfer.value) else { return .failure(Outside("transfer \(i.transfer)")) }
        guard let m = SourceColorDeclaration.Matrix(rawValue: i.matrix.value) else { return .failure(Outside("matrix \(i.matrix)")) }
        return .success(SourceColorDeclaration(primaries: p, transfer: t, matrix: m))
    }

    /// Applies the policy to every video track of a composition being planned. Returns what was applied (for diagnostics).
    @discardableResult
    static func apply(to tracks: [AVMutableCompositionTrack]) async throws -> [String] {
        var applied: [String] = []
        for tr in tracks {
            for fd in try await tr.load(.formatDescriptions) where CMFormatDescriptionGetMediaType(fd) == kCMMediaType_Video {
                guard let replacement = taggedReplacement(fd) else { continue }
                tr.replaceFormatDescription(fd, with: replacement)
                applied.append("track \(tr.trackID): \(interpret(fd))")
            }
        }
        return applied
    }

    /// BT.709 output colour properties: the ProductFrameCompositor rendering composition (declares the colour the compositor produces, so
    /// AVAssetExportSession writes BT.709) and the built-in-compositor fallback (sources outside the SDR normalizer).
    static func setOutput(_ vc: AVMutableVideoComposition) {
        vc.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        vc.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        vc.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
    }
}
