import Cocoa

final class AppController: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate,
    NSCollectionViewDataSource, NSCollectionViewDelegate {
    let lib = Library.shared
    var window: NSWindow!
    let albumsTable = NSTableView()
    let collectionView = NSCollectionView()
    var albumHeader: NSTextField!
    var titleField: NSTextField!
    var subtitleField: NSTextField!
    var titleFontBox: NSComboBox!
    var bodyFontBox: NSComboBox!
    var perPagePopup: NSPopUpButton!
    var formatPopup: NSPopUpButton!
    var thumbs = [String: NSImage]()

    var pending = [URL]()
    var targetAlbumID = ""
    var totalToImport = 0
    var imported = 0
    var editor: EditorController?

    // MARK: - Avvio

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        loadSettingsIntoUI()
        albumsTable.reloadData()
        if !lib.data.albums.isEmpty {
            albumsTable.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
        collectionView.reloadData()
        updateHeader()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "Esci da Album Catalog", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Modifica")
        editItem.submenu = edit
        edit.addItem(withTitle: "Taglia", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copia", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Incolla", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Seleziona tutto", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = main
    }

    func updateHeader() {
        if let i = selectedAlbumIndex {
            let a = lib.data.albums[i]
            albumHeader.stringValue = "\(a.name) — \(a.photos.count) foto"
        } else {
            albumHeader.stringValue = "Crea un album per iniziare"
        }
    }

    func separator(_ frame: NSRect, _ mask: NSView.AutoresizingMask) -> NSBox {
        let box = NSBox(frame: frame)
        box.boxType = .separator
        box.autoresizingMask = mask
        return box
    }

    func sectionLabel(_ text: String, y: CGFloat) -> NSTextField {
        let l = makeLabel(text, NSRect(x: 1000, y: y, width: 270, height: 18))
        l.alignment = .left
        l.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        l.textColor = NSColor.secondaryLabelColor
        l.autoresizingMask = [.minXMargin, .minYMargin]
        return l
    }

    func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Album Catalog"
        window.minSize = NSSize(width: 1100, height: 700)
        window.isReleasedWhenClosed = false
        let content = window.contentView!

        // Colonna sinistra: album
        let albumsScroll = NSScrollView(frame: NSRect(x: 0, y: 90, width: 230, height: 710))
        albumsScroll.autoresizingMask = [.height]
        albumsScroll.hasVerticalScroller = true
        albumsScroll.drawsBackground = false
        let nameCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        nameCol.width = 210
        albumsTable.addTableColumn(nameCol)
        albumsTable.headerView = nil
        albumsTable.rowHeight = 28
        albumsTable.selectionHighlightStyle = .sourceList
        albumsTable.dataSource = self
        albumsTable.delegate = self
        albumsScroll.documentView = albumsTable
        content.addSubview(albumsScroll)

        content.addSubview(makeButton("Nuovo", NSRect(x: 10, y: 52, width: 66, height: 28), self, #selector(newAlbum)))
        content.addSubview(makeButton("Rinomina", NSRect(x: 80, y: 52, width: 76, height: 28), self, #selector(renameAlbum)))
        content.addSubview(makeButton("Elimina", NSRect(x: 160, y: 52, width: 62, height: 28), self, #selector(deleteAlbum)))
        content.addSubview(makeButton("▲ Sposta su", NSRect(x: 10, y: 14, width: 100, height: 28), self, #selector(albumUp)))
        content.addSubview(makeButton("▼ Sposta giù", NSRect(x: 114, y: 14, width: 108, height: 28), self, #selector(albumDown)))
        content.addSubview(separator(NSRect(x: 230, y: 0, width: 1, height: 800), [.height]))

        // Centro: foto dell'album
        albumHeader = makeLabel("", NSRect(x: 250, y: 752, width: 720, height: 30))
        albumHeader.alignment = .left
        albumHeader.font = NSFont.systemFont(ofSize: 22, weight: .semibold)
        albumHeader.autoresizingMask = [.width, .minYMargin]
        content.addSubview(albumHeader)

        let layout = NSCollectionViewFlowLayout()
        layout.itemSize = NSSize(width: 150, height: 170)
        layout.sectionInset = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        layout.minimumInteritemSpacing = 12
        layout.minimumLineSpacing = 12
        collectionView.collectionViewLayout = layout
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = false
        collectionView.backgroundColors = [NSColor.controlBackgroundColor]
        collectionView.register(PhotoItem.self, forItemWithIdentifier: PhotoItem.identifier)
        collectionView.autoresizingMask = [.width]

        let photosScroll = NSScrollView(frame: NSRect(x: 240, y: 56, width: 740, height: 686))
        photosScroll.autoresizingMask = [.width, .height]
        photosScroll.hasVerticalScroller = true
        photosScroll.borderType = .bezelBorder
        photosScroll.documentView = collectionView
        content.addSubview(photosScroll)

        content.addSubview(makeButton("Aggiungi foto…", NSRect(x: 240, y: 14, width: 140, height: 28), self, #selector(addPhotos)))
        content.addSubview(makeButton("Rimuovi", NSRect(x: 385, y: 14, width: 80, height: 28), self, #selector(removePhoto)))
        content.addSubview(makeButton("◀ Prima", NSRect(x: 470, y: 14, width: 80, height: 28), self, #selector(photoUp)))
        content.addSubview(makeButton("Dopo ▶", NSRect(x: 555, y: 14, width: 80, height: 28), self, #selector(photoDown)))
        content.addSubview(separator(NSRect(x: 989, y: 0, width: 1, height: 800), [.minXMargin, .height]))

        // Colonna destra: impostazioni del catalogo
        let inspectorTitle = makeLabel("Catalogo", NSRect(x: 1000, y: 752, width: 270, height: 30))
        inspectorTitle.alignment = .left
        inspectorTitle.font = NSFont.systemFont(ofSize: 22, weight: .semibold)
        inspectorTitle.autoresizingMask = [.minXMargin, .minYMargin]
        content.addSubview(inspectorTitle)

        content.addSubview(sectionLabel("TITOLO", y: 715))
        titleField = NSTextField(frame: NSRect(x: 1000, y: 688, width: 270, height: 24))
        titleField.autoresizingMask = [.minXMargin, .minYMargin]
        titleField.target = self
        titleField.action = #selector(settingsChanged)
        content.addSubview(titleField)

        content.addSubview(sectionLabel("SOTTOTITOLO", y: 653))
        subtitleField = NSTextField(frame: NSRect(x: 1000, y: 626, width: 270, height: 24))
        subtitleField.autoresizingMask = [.minXMargin, .minYMargin]
        subtitleField.target = self
        subtitleField.action = #selector(settingsChanged)
        content.addSubview(subtitleField)

        let families = NSFontManager.shared.availableFontFamilies
        content.addSubview(sectionLabel("FONT DEI TITOLI", y: 591))
        titleFontBox = NSComboBox(frame: NSRect(x: 1000, y: 564, width: 270, height: 26))
        titleFontBox.autoresizingMask = [.minXMargin, .minYMargin]
        titleFontBox.addItems(withObjectValues: families)
        titleFontBox.numberOfVisibleItems = 15
        titleFontBox.target = self
        titleFontBox.action = #selector(settingsChanged)
        content.addSubview(titleFontBox)

        content.addSubview(sectionLabel("FONT DEL TESTO", y: 529))
        bodyFontBox = NSComboBox(frame: NSRect(x: 1000, y: 502, width: 270, height: 26))
        bodyFontBox.autoresizingMask = [.minXMargin, .minYMargin]
        bodyFontBox.addItems(withObjectValues: families)
        bodyFontBox.numberOfVisibleItems = 15
        bodyFontBox.target = self
        bodyFontBox.action = #selector(settingsChanged)
        content.addSubview(bodyFontBox)

        content.addSubview(sectionLabel("FORMATO PAGINA", y: 467))
        formatPopup = NSPopUpButton(frame: NSRect(x: 1000, y: 440, width: 270, height: 26), pullsDown: false)
        formatPopup.autoresizingMask = [.minXMargin, .minYMargin]
        formatPopup.addItems(withTitles: PDFExporter.formats.map { $0.name })
        formatPopup.target = self
        formatPopup.action = #selector(settingsChanged)
        content.addSubview(formatPopup)

        content.addSubview(sectionLabel("FOTO PER PAGINA", y: 405))
        perPagePopup = NSPopUpButton(frame: NSRect(x: 1000, y: 378, width: 270, height: 26), pullsDown: false)
        perPagePopup.autoresizingMask = [.minXMargin, .minYMargin]
        perPagePopup.addItems(withTitles: ["1", "2", "4", "6"])
        perPagePopup.target = self
        perPagePopup.action = #selector(settingsChanged)
        content.addSubview(perPagePopup)

        let export = makeButton("Esporta PDF…", NSRect(x: 1000, y: 14, width: 270, height: 36), self, #selector(exportPDF))
        export.autoresizingMask = [.minXMargin]
        export.keyEquivalent = "\r"
        content.addSubview(export)

        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    func loadSettingsIntoUI() {
        let s = lib.data.settings
        titleField.stringValue = s.title
        subtitleField.stringValue = s.subtitle
        titleFontBox.stringValue = s.titleFont
        bodyFontBox.stringValue = s.bodyFont
        formatPopup.selectItem(at: min(max(s.format, 0), PDFExporter.formats.count - 1))
        perPagePopup.selectItem(withTitle: String(s.photosPerPage))
    }

    @objc func settingsChanged(_ sender: Any?) {
        var s = lib.data.settings
        s.title = titleField.stringValue
        s.subtitle = subtitleField.stringValue
        s.titleFont = titleFontBox.stringValue
        s.bodyFont = bodyFontBox.stringValue
        s.format = formatPopup.indexOfSelectedItem
        s.photosPerPage = Int(perPagePopup.titleOfSelectedItem ?? "2") ?? 2
        lib.data.settings = s
        lib.save()
    }

    // MARK: - Tabelle

    var selectedAlbumIndex: Int? {
        let r = albumsTable.selectedRow
        return r >= 0 && r < lib.data.albums.count ? r : nil
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        return lib.data.albums.count
    }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        guard row < lib.data.albums.count else { return nil }
        let a = lib.data.albums[row]
        return "\(row + 1). \(a.name)  (\(a.photos.count))"
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        collectionView.reloadData()
        updateHeader()
    }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        guard let i = selectedAlbumIndex else { return 0 }
        return lib.data.albums[i].photos.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: PhotoItem.identifier, for: indexPath)
        if let i = selectedAlbumIndex, indexPath.item < lib.data.albums[i].photos.count {
            item.imageView?.image = thumbnail(lib.data.albums[i].photos[indexPath.item].id)
            item.textField?.stringValue = "\(indexPath.item + 1)"
        }
        return item
    }

    func thumbnail(_ id: String) -> NSImage? {
        if let t = thumbs[id] { return t }
        guard let cg = ImageTools.load(lib.photoURL(id), maxPixel: 260) else { return nil }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        thumbs[id] = img
        return img
    }

    func reloadAll(selectAlbum index: Int? = nil) {
        lib.save()
        albumsTable.reloadData()
        if let i = index, i >= 0, i < lib.data.albums.count {
            albumsTable.selectRowIndexes(IndexSet(integer: i), byExtendingSelection: false)
        }
        collectionView.reloadData()
        updateHeader()
    }

    // MARK: - Album

    func promptText(_ title: String, _ initial: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Annulla")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = initial
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = field.stringValue.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    func message(_ text: String) {
        let alert = NSAlert()
        alert.messageText = text
        alert.runModal()
    }

    @objc func newAlbum() {
        guard let name = promptText("Nome del nuovo album", "") else { return }
        lib.data.albums.append(Album(id: UUID().uuidString, name: name, photos: []))
        reloadAll(selectAlbum: lib.data.albums.count - 1)
    }

    @objc func renameAlbum() {
        guard let i = selectedAlbumIndex,
            let name = promptText("Nuovo nome dell'album", lib.data.albums[i].name) else { return }
        lib.data.albums[i].name = name
        reloadAll(selectAlbum: i)
    }

    @objc func deleteAlbum() {
        guard let i = selectedAlbumIndex else { return }
        let alert = NSAlert()
        alert.messageText = "Eliminare l'album \"\(lib.data.albums[i].name)\" e le sue foto?"
        alert.addButton(withTitle: "Elimina")
        alert.addButton(withTitle: "Annulla")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for p in lib.data.albums[i].photos {
            try? FileManager.default.removeItem(at: lib.photoURL(p.id))
        }
        lib.data.albums.remove(at: i)
        reloadAll(selectAlbum: min(i, lib.data.albums.count - 1))
    }

    func moveAlbum(_ delta: Int) {
        guard let i = selectedAlbumIndex else { return }
        let j = i + delta
        guard j >= 0, j < lib.data.albums.count else { return }
        lib.data.albums.swapAt(i, j)
        reloadAll(selectAlbum: j)
    }

    @objc func albumUp() { moveAlbum(-1) }
    @objc func albumDown() { moveAlbum(1) }

    // MARK: - Foto

    @objc func addPhotos() {
        guard let i = selectedAlbumIndex else {
            message("Seleziona o crea prima un album.")
            return
        }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedFileTypes = ["jpg", "jpeg", "png", "heic", "tif", "tiff"]
        guard panel.runModal() == .OK else { return }
        pending = panel.urls.sorted { $0.lastPathComponent < $1.lastPathComponent }
        targetAlbumID = lib.data.albums[i].id
        totalToImport = pending.count
        imported = 0
        processNext()
    }

    func processNext() {
        guard !pending.isEmpty else { return }
        let url = pending.removeFirst()
        imported += 1
        guard let img = ImageTools.load(url, maxPixel: 3600) else {
            processNext()
            return
        }
        editor = EditorController(source: img, title: "Foto \(imported) di \(totalToImport) — \(url.lastPathComponent)") { [weak self] result in
            guard let strongSelf = self else { return }
            if let r = result { strongSelf.store(r) }
            DispatchQueue.main.async { strongSelf.processNext() }
        }
    }

    func store(_ img: CGImage) {
        guard let ai = lib.data.albums.firstIndex(where: { $0.id == targetAlbumID }) else { return }
        let id = UUID().uuidString
        guard ImageTools.saveJPEG(img, to: lib.photoURL(id)) else {
            message("Impossibile salvare la foto.")
            return
        }
        lib.data.albums[ai].photos.append(Photo(id: id))
        reloadAll(selectAlbum: ai)
    }

    var selectedPhotoIndex: Int? {
        return collectionView.selectionIndexPaths.first?.item
    }

    @objc func removePhoto() {
        guard let ai = selectedAlbumIndex, let r = selectedPhotoIndex,
            r < lib.data.albums[ai].photos.count else { return }
        let p = lib.data.albums[ai].photos.remove(at: r)
        try? FileManager.default.removeItem(at: lib.photoURL(p.id))
        thumbs[p.id] = nil
        reloadAll(selectAlbum: ai)
    }

    func movePhoto(_ delta: Int) {
        guard let ai = selectedAlbumIndex, let r = selectedPhotoIndex else { return }
        let j = r + delta
        guard j >= 0, j < lib.data.albums[ai].photos.count else { return }
        lib.data.albums[ai].photos.swapAt(r, j)
        reloadAll(selectAlbum: ai)
        collectionView.selectionIndexPaths = [IndexPath(item: j, section: 0)]
    }

    @objc func photoUp() { movePhoto(-1) }
    @objc func photoDown() { movePhoto(1) }

    // MARK: - Esportazione

    @objc func exportPDF() {
        settingsChanged(nil)
        if lib.data.albums.isEmpty {
            message("Non ci sono album da esportare.")
            return
        }
        let panel = NSSavePanel()
        panel.allowedFileTypes = ["pdf"]
        panel.nameFieldStringValue = "Catalogo.pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if PDFExporter(data: lib.data).export(to: url) {
            NSWorkspace.shared.open(url)
        } else {
            message("Esportazione non riuscita.")
        }
    }
}
