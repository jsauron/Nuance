import Foundation

#if os(iOS)
import Vision
import ImageIO
enum CaptureText {
    nonisolated static func recognize(_ data: Data) async throws -> [String] {
        try Task.checkCancellation()
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["fr-FR", "en-US"]
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        guard data.count <= 16_000_000, let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600
              ] as CFDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        try Task.checkCancellation()
        var groups = [String]()
        var previous: CGRect?
        for observation in (request.results ?? []).sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
            try Task.checkCancellation()
            let box = observation.boundingBox
            guard box.maxY < 0.93, box.minY > 0.055,
                  var text = observation.topCandidates(1).first?.string else { continue }
            // Suppress common timestamps and mask contact details before displaying the editable preview.
            if text.range(of: #"^\d{1,2}:\d{2}(\s*[AP]M)?$"#, options: .regularExpression) != nil { continue }
            for pattern in [#"(?i)[\w.+-]+@[\w.-]+\.\w+"#, #"\+?\d(?:[ .()-]*\d){7,}"#, #"(?i)https?://\S+"#] {
                text = text.replacingOccurrences(of: pattern, with: "[masqué]", options: .regularExpression)
            }
            if let last = previous, !groups.isEmpty,
               abs(box.minX - last.minX) < 0.022,
               abs(box.height - last.height) < last.height * 0.35,
               last.minY - box.maxY >= -0.003, last.minY - box.maxY < last.height * 0.65 {
                groups[groups.count - 1] += " " + text
            } else { groups.append(text) }
            previous = box
        }
        return groups
    }
}
#endif
