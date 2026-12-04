import Cocoa

final class PhotoItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("photo")

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 150, height: 170))
        v.wantsLayer = true
        v.layer?.cornerRadius = 6
        view = v

        let thumb = NSImageView(frame: NSRect(x: 10, y: 34, width: 130, height: 126))
        thumb.imageScaling = .scaleProportionallyUpOrDown
        v.addSubview(thumb)
        imageView = thumb

        let label = NSTextField(labelWithString: "")
        label.frame = NSRect(x: 0, y: 8, width: 150, height: 18)
        label.alignment = .center
        label.font = NSFont.systemFont(ofSize: 11)
        v.addSubview(label)
        textField = label
    }

    override var isSelected: Bool {
        didSet {
            view.layer?.backgroundColor = isSelected ? NSColor.selectedControlColor.cgColor : nil
        }
    }
}
