import Cocoa
import CoreImage

// Tutti i punti sono in pixel dell'immagine, con origine in basso a sinistra.
enum ImageTools {
    static let ciContext = CIContext()

    static func load(_ url: URL, maxPixel: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    static func makeContext(_ w: Int, _ h: Int) -> CGContext? {
        return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                         space: CGColorSpaceCreateDeviceRGB(),
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    static func resized(_ img: CGImage, maxDim: Int) -> CGImage {
        let m = max(img.width, img.height)
        if m <= maxDim { return img }
        let s = CGFloat(maxDim) / CGFloat(m)
        let w = max(1, Int(CGFloat(img.width) * s))
        let h = max(1, Int(CGFloat(img.height) * s))
        guard let ctx = makeContext(w, h) else { return img }
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage() ?? img
    }

    // turns = quarti di giro in senso orario
    static func rotated(_ img: CGImage, turns: Int) -> CGImage {
        let t = ((turns % 4) + 4) % 4
        if t == 0 { return img }
        let w = img.width, h = img.height
        let nw = t % 2 == 1 ? h : w
        let nh = t % 2 == 1 ? w : h
        guard let ctx = makeContext(nw, nh) else { return img }
        ctx.translateBy(x: CGFloat(nw) / 2, y: CGFloat(nh) / 2)
        ctx.rotate(by: -CGFloat(t) * CGFloat.pi / 2)
        ctx.draw(img, in: CGRect(x: -CGFloat(w) / 2, y: -CGFloat(h) / 2, width: CGFloat(w), height: CGFloat(h)))
        return ctx.makeImage() ?? img
    }

    // Ordine: alto-sx, alto-dx, basso-dx, basso-sx
    static func detectCorners(_ img: CGImage) -> [CGPoint] {
        let w = CGFloat(img.width), h = CGFloat(img.height)
        let fallback = [CGPoint(x: w * 0.08, y: h * 0.92), CGPoint(x: w * 0.92, y: h * 0.92),
                        CGPoint(x: w * 0.92, y: h * 0.08), CGPoint(x: w * 0.08, y: h * 0.08)]
        let detector = CIDetector(ofType: CIDetectorTypeRectangle, context: nil,
                                  options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let rects = detector?.features(in: CIImage(cgImage: img)).compactMap { $0 as? CIRectangleFeature } ?? []
        guard let best = rects.max(by: { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }) else {
            return fallback
        }
        return [best.topLeft, best.topRight, best.bottomRight, best.bottomLeft]
    }

    static func correct(_ img: CGImage, corners c: [CGPoint]) -> CGImage? {
        guard c.count == 4, let f = CIFilter(name: "CIPerspectiveCorrection") else { return nil }
        f.setValue(CIImage(cgImage: img), forKey: kCIInputImageKey)
        f.setValue(CIVector(cgPoint: c[0]), forKey: "inputTopLeft")
        f.setValue(CIVector(cgPoint: c[1]), forKey: "inputTopRight")
        f.setValue(CIVector(cgPoint: c[2]), forKey: "inputBottomRight")
        f.setValue(CIVector(cgPoint: c[3]), forKey: "inputBottomLeft")
        guard let out = f.outputImage, !out.extent.isInfinite, !out.extent.isEmpty,
            out.extent.width >= 1, out.extent.height >= 1 else { return nil }
        return ciContext.createCGImage(out, from: out.extent)
    }

    static func faceCount(_ img: CGImage) -> Int {
        let detector = CIDetector(ofType: CIDetectorTypeFace, context: nil,
                                  options: [CIDetectorAccuracy: CIDetectorAccuracyLow])
        return detector?.features(in: CIImage(cgImage: img)).count ?? 0
    }

    // Prova le 4 rotazioni e sceglie quella in cui vengono trovati più volti in posizione dritta.
    // Senza volti restituisce 0 (nessuna rotazione).
    static func bestTurns(_ img: CGImage) -> Int {
        let small = resized(img, maxDim: 1000)
        var best = 0
        var bestCount = faceCount(small)
        for t in 1..<4 {
            let c = faceCount(rotated(small, turns: t))
            if c > bestCount {
                best = t
                bestCount = c
            }
        }
        return best
    }

    static func saveJPEG(_ img: CGImage, to url: URL, quality: CGFloat = 0.9) -> Bool {
        let rep = NSBitmapImageRep(cgImage: img)
        guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: quality]) else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
