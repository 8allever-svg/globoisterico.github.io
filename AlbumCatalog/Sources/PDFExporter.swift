import Cocoa

final class PDFExporter {
    static let formats: [(name: String, size: CGSize)] = [
        ("A4 verticale", CGSize(width: 595, height: 842)),
        ("A4 orizzontale", CGSize(width: 842, height: 595)),
        ("Quadrato 24 cm", CGSize(width: 680, height: 680))
    ]

    let data: LibraryData
    let settings: Settings
    let page: CGSize
    var ctx: CGContext!

    let dark = NSColor(calibratedRed: 0.10, green: 0.09, blue: 0.09, alpha: 1)
    let paper = NSColor(calibratedRed: 0.97, green: 0.95, blue: 0.91, alpha: 1)
    let accent = NSColor(calibratedRed: 0.78, green: 0.62, blue: 0.32, alpha: 1)
    let ink = NSColor(calibratedRed: 0.17, green: 0.15, blue: 0.13, alpha: 1)

    init(data: LibraryData) {
        self.data = data
        settings = data.settings
        let idx = min(max(data.settings.format, 0), PDFExporter.formats.count - 1)
        page = PDFExporter.formats[idx].size
    }

    var portrait: Bool { return page.height >= page.width }

    func font(_ family: String, _ size: CGFloat) -> NSFont {
        return NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size)
            ?? NSFont.systemFont(ofSize: size)
    }

    func text(_ s: String, _ f: NSFont, _ color: NSColor, _ rect: CGRect, _ align: NSTextAlignment) {
        let ps = NSMutableParagraphStyle()
        ps.alignment = align
        ps.lineBreakMode = .byWordWrapping
        let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color, .paragraphStyle: ps]
        (s as NSString).draw(with: rect, options: [.usesLineFragmentOrigin], attributes: attrs)
    }

    func fill(_ color: NSColor) {
        ctx.setFillColor(color.cgColor)
        ctx.fill(CGRect(origin: .zero, size: page))
    }

    func line(_ y: CGFloat, _ x1: CGFloat, _ x2: CGFloat) {
        ctx.setStrokeColor(accent.cgColor)
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: x1, y: y))
        ctx.addLine(to: CGPoint(x: x2, y: y))
        ctx.strokePath()
    }

    func pages(for album: Album) -> Int {
        let per = max(1, settings.photosPerPage)
        return (album.photos.count + per - 1) / per
    }

    func grid() -> (cols: Int, rows: Int) {
        switch settings.photosPerPage {
        case 1: return (1, 1)
        case 2: return portrait ? (1, 2) : (2, 1)
        case 4: return (2, 2)
        default: return portrait ? (2, 3) : (3, 2)
        }
    }

    func export(to url: URL) -> Bool {
        var box = CGRect(origin: .zero, size: page)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return false }
        ctx = context
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

        let rowsPerIndexPage = max(1, Int((page.height - 220) / 30))
        let indexPages = max(1, (data.albums.count + rowsPerIndexPage - 1) / rowsPerIndexPage)
        var starts = [Int]()
        var next = 2 + indexPages + 1
        for a in data.albums {
            starts.append(next)
            next += 1 + pages(for: a)
        }

        var pageNo = 1
        cover()
        for ip in 0..<indexPages {
            pageNo += 1
            indexPage(ip, rowsPerIndexPage, starts, pageNo)
        }
        for (i, album) in data.albums.enumerated() {
            pageNo += 1
            separator(album, i + 1)
            let per = max(1, settings.photosPerPage)
            var j = 0
            while j < album.photos.count {
                pageNo += 1
                photoPage(album, Array(album.photos[j..<min(j + per, album.photos.count)]), pageNo)
                j += per
            }
        }

        NSGraphicsContext.restoreGraphicsState()
        context.closePDF()
        return true
    }

    func cover() {
        ctx.beginPDFPage(nil)
        fill(dark)
        let w = page.width
        text(settings.title, font(settings.titleFont, 46), accent,
             CGRect(x: 50, y: page.height * 0.42, width: w - 100, height: page.height * 0.3), .center)
        line(page.height * 0.40, w * 0.3, w * 0.7)
        text(settings.subtitle, font(settings.bodyFont, 18), NSColor(calibratedWhite: 0.85, alpha: 1),
             CGRect(x: 50, y: page.height * 0.30, width: w - 100, height: 80), .center)
        let count = data.albums.reduce(0) { $0 + $1.photos.count }
        text("\(data.albums.count) album · \(count) fotografie", font(settings.bodyFont, 11),
             NSColor(calibratedWhite: 0.6, alpha: 1), CGRect(x: 50, y: 50, width: w - 100, height: 30), .center)
        ctx.endPDFPage()
    }

    func indexPage(_ n: Int, _ rows: Int, _ starts: [Int], _ pageNo: Int) {
        ctx.beginPDFPage(nil)
        fill(paper)
        let w = page.width
        text("Indice", font(settings.titleFont, 32), ink, CGRect(x: 60, y: page.height - 110, width: w - 120, height: 50), .left)
        line(page.height - 120, 60, w - 60)
        var y = page.height - 160
        let first = n * rows
        let last = min(first + rows, data.albums.count)
        if first < last {
            for i in first..<last {
                text("\(i + 1). \(data.albums[i].name)", font(settings.bodyFont, 15), ink,
                     CGRect(x: 60, y: y - 22, width: w - 180, height: 26), .left)
                text("\(starts[i])", font(settings.bodyFont, 15), ink,
                     CGRect(x: w - 140, y: y - 22, width: 80, height: 26), .right)
                y -= 30
            }
        }
        footer(nil, pageNo)
        ctx.endPDFPage()
    }

    func separator(_ album: Album, _ number: Int) {
        ctx.beginPDFPage(nil)
        fill(dark)
        let w = page.width
        text(String(format: "ALBUM %02d", number), font(settings.bodyFont, 13), accent,
             CGRect(x: 50, y: page.height * 0.62, width: w - 100, height: 24), .center)
        line(page.height * 0.60, w * 0.35, w * 0.65)
        text(album.name, font(settings.titleFont, 40), NSColor(calibratedWhite: 0.95, alpha: 1),
             CGRect(x: 50, y: page.height * 0.30, width: w - 100, height: page.height * 0.28), .center)
        text("\(album.photos.count) fotografie", font(settings.bodyFont, 12), NSColor(calibratedWhite: 0.6, alpha: 1),
             CGRect(x: 50, y: page.height * 0.24, width: w - 100, height: 24), .center)
        ctx.endPDFPage()
    }

    func footer(_ album: String?, _ pageNo: Int) {
        let f = font(settings.bodyFont, 9)
        let c = NSColor(calibratedWhite: 0.4, alpha: 1)
        text("\(pageNo)", f, c, CGRect(x: 0, y: 28, width: page.width, height: 16), .center)
        if let a = album {
            text(a.uppercased(), f, accent, CGRect(x: 50, y: page.height - 44, width: page.width - 100, height: 16), .center)
        }
    }

    func photoPage(_ album: Album, _ photos: [Photo], _ pageNo: Int) {
        ctx.beginPDFPage(nil)
        fill(paper)
        let g = grid()
        let area = CGRect(x: 48, y: 64, width: page.width - 96, height: page.height - 64 - 70)
        let gap: CGFloat = 18
        let cw = (area.width - gap * CGFloat(g.cols - 1)) / CGFloat(g.cols)
        let ch = (area.height - gap * CGFloat(g.rows - 1)) / CGFloat(g.rows)
        for (i, p) in photos.enumerated() {
            let col = i % g.cols
            let row = i / g.cols
            let cell = CGRect(x: area.minX + CGFloat(col) * (cw + gap),
                              y: area.maxY - CGFloat(row + 1) * ch - CGFloat(row) * gap,
                              width: cw, height: ch)
            autoreleasepool {
                drawPhoto(Library.shared.photoURL(p.id), in: cell)
            }
        }
        footer(album.name, pageNo)
        ctx.endPDFPage()
    }

    func drawPhoto(_ url: URL, in cell: CGRect) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
            let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return }
        let avail = cell.insetBy(dx: 8, dy: 8)
        let iw = CGFloat(img.width), ih = CGFloat(img.height)
        let s = min(avail.width / iw, avail.height / ih)
        let r = CGRect(x: avail.midX - iw * s / 2, y: avail.midY - ih * s / 2, width: iw * s, height: ih * s)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: NSColor(calibratedWhite: 0, alpha: 0.35).cgColor)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(r.insetBy(dx: -6, dy: -6))
        ctx.restoreGState()
        ctx.draw(img, in: r)
    }
}
