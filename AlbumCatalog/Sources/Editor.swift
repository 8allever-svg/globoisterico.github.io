import Cocoa

final class CornerView: NSView {
    var image: CGImage? { didSet { needsDisplay = true } }
    var corners: [CGPoint] = [] { didSet { needsDisplay = true } }
    var onChange: (() -> Void)?
    private var active: Int?

    override var acceptsFirstResponder: Bool { return true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { return true }

    func fitRect() -> CGRect {
        guard let img = image else { return .zero }
        let iw = CGFloat(img.width), ih = CGFloat(img.height)
        let s = min((bounds.width - 20) / iw, (bounds.height - 20) / ih)
        let w = iw * s, h = ih * s
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
    }

    func toView(_ p: CGPoint) -> CGPoint {
        guard let img = image else { return .zero }
        let r = fitRect()
        let s = r.width / CGFloat(img.width)
        return CGPoint(x: r.minX + p.x * s, y: r.minY + p.y * s)
    }

    func toImage(_ v: CGPoint) -> CGPoint {
        guard let img = image else { return .zero }
        let r = fitRect()
        let s = r.width / CGFloat(img.width)
        let x = min(max((v.x - r.minX) / s, 0), CGFloat(img.width))
        let y = min(max((v.y - r.minY) / s, 0), CGFloat(img.height))
        return CGPoint(x: x, y: y)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(calibratedWhite: 0.15, alpha: 1).setFill()
        bounds.fill()
        guard let img = image, let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.draw(img, in: fitRect())
        guard corners.count == 4 else { return }
        let pts = corners.map { toView($0) }
        let path = NSBezierPath()
        path.move(to: pts[0])
        for p in pts.dropFirst() { path.line(to: p) }
        path.close()
        path.lineWidth = 2
        NSColor.yellow.setStroke()
        path.stroke()
        for p in pts {
            let dot = NSBezierPath(ovalIn: NSRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18))
            NSColor(calibratedRed: 1, green: 0.9, blue: 0, alpha: 0.6).setFill()
            dot.fill()
            NSColor.black.setStroke()
            dot.lineWidth = 1
            dot.stroke()
        }
    }

    // Un clic sposta l'angolo più vicino nel punto cliccato, poi si può trascinare.
    override func mouseDown(with event: NSEvent) {
        guard corners.count == 4 else { return }
        let v = convert(event.locationInWindow, from: nil)
        var best = 0
        var bestDist = CGFloat.greatestFiniteMagnitude
        for (i, c) in corners.enumerated() {
            let p = toView(c)
            let d = hypot(p.x - v.x, p.y - v.y)
            if d < bestDist {
                bestDist = d
                best = i
            }
        }
        active = best
        corners[best] = toImage(v)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let a = active else { return }
        corners[a] = toImage(convert(event.locationInWindow, from: nil))
    }

    override func mouseUp(with event: NSEvent) {
        if active != nil {
            active = nil
            onChange?()
        }
    }
}

final class EditorController: NSObject, NSWindowDelegate {
    let window: NSWindow
    let cornerView = CornerView(frame: NSRect(x: 10, y: 60, width: 700, height: 670))
    let preview = NSImageView(frame: NSRect(x: 720, y: 60, width: 450, height: 670))
    let source: CGImage
    var turns = 0
    var finished = false
    let completion: (CGImage?) -> Void

    init(source: CGImage, title: String, completion: @escaping (CGImage?) -> Void) {
        self.source = source
        self.completion = completion
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 740),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init()

        window.title = title
        window.delegate = self
        window.isReleasedWhenClosed = false
        let content = window.contentView!

        cornerView.image = source
        cornerView.onChange = { [weak self] in self?.updatePreview() }
        content.addSubview(cornerView)

        preview.imageScaling = .scaleProportionallyUpOrDown
        preview.imageFrameStyle = .grayBezel
        content.addSubview(preview)

        content.addSubview(makeButton("Rileva angoli", NSRect(x: 10, y: 15, width: 110, height: 30), self, #selector(redetect)))
        content.addSubview(makeButton("↺", NSRect(x: 130, y: 15, width: 40, height: 30), self, #selector(rotateLeft)))
        content.addSubview(makeButton("↻", NSRect(x: 175, y: 15, width: 40, height: 30), self, #selector(rotateRight)))
        content.addSubview(makeButton("Orienta con i volti", NSRect(x: 225, y: 15, width: 150, height: 30), self, #selector(autoOrient)))
        let hint = makeLabel("Trascina i 4 punti sugli angoli della foto (o clicca vicino a un angolo).",
                             NSRect(x: 385, y: 20, width: 420, height: 20))
        hint.alignment = .left
        hint.font = NSFont.systemFont(ofSize: 11)
        content.addSubview(hint)
        content.addSubview(makeButton("Salta", NSRect(x: 920, y: 15, width: 100, height: 30), self, #selector(skip)))
        let save = makeButton("Salva nell'album", NSRect(x: 1025, y: 15, width: 145, height: 30), self, #selector(save))
        save.keyEquivalent = "\r"
        content.addSubview(save)

        cornerView.corners = ImageTools.detectCorners(source)
        turns = ImageTools.bestTurns(correctedImage() ?? source)
        updatePreview()

        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func correctedImage() -> CGImage? {
        return ImageTools.correct(source, corners: cornerView.corners)
    }

    func finalImage() -> CGImage? {
        guard let c = correctedImage() else { return nil }
        return ImageTools.rotated(c, turns: turns)
    }

    func updatePreview() {
        if let img = finalImage() {
            preview.image = NSImage(cgImage: img, size: NSSize(width: img.width, height: img.height))
        }
    }

    @objc func redetect() {
        cornerView.corners = ImageTools.detectCorners(source)
        updatePreview()
    }

    @objc func rotateLeft() {
        turns -= 1
        updatePreview()
    }

    @objc func rotateRight() {
        turns += 1
        updatePreview()
    }

    @objc func autoOrient() {
        if let c = correctedImage() {
            turns = ImageTools.bestTurns(c)
            updatePreview()
        }
    }

    @objc func save() {
        guard let img = finalImage() else {
            NSSound.beep()
            return
        }
        finished = true
        window.close()
        completion(img)
    }

    @objc func skip() {
        finished = true
        window.close()
        completion(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if !finished {
            finished = true
            completion(nil)
        }
    }
}
