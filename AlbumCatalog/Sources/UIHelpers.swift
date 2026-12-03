import Cocoa

func makeButton(_ title: String, _ frame: NSRect, _ target: AnyObject, _ action: Selector) -> NSButton {
    let b = NSButton(frame: frame)
    b.title = title
    b.bezelStyle = .rounded
    b.target = target
    b.action = action
    return b
}

func makeLabel(_ text: String, _ frame: NSRect) -> NSTextField {
    let l = NSTextField(frame: frame)
    l.stringValue = text
    l.isEditable = false
    l.isBordered = false
    l.drawsBackground = false
    l.alignment = .right
    return l
}
