import Cocoa

final class AppController: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate {
    let lib = Library.shared
    var window: NSWindow!
    let albumsTable = NSTableView()
    let photosTable = NSTableView()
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
        photosTable.reloadData()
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

    func configure(_ table: NSTableView, _ scroll: NSScrollView) {
        table.dataSource = self
        table.delegate = self
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
    }

    func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Album Catalog"
        window.minSize = NSSize(width: 1000, height: 600)
        window.isReleasedWhenClosed = false
        let content = window.contentView!

        // Elenco album
        let albumsScroll = NSScrollView(frame: NSRect(x: 10, y: 150, width: 300, height: 600))
        albumsScroll.autoresizingMask = [.height]
        let nameCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        nameCol.title = "Album"
        nameCol.width = 280
        albumsTable.addTableColumn(nameCol)
        configure(albumsTable, albumsScroll)
        content.addSubview(albumsScroll)

        content.addSubview(makeButton("Nuovo", NSRect(x: 10, y: 115, width: 66, height: 28), self, #selector(newAlbum)))
        content.addSubview(makeButton("Rinomina", NSRect(x: 81, y: 115, width: 76, height: 28), self, #selector(renameAlbum)))
        content.addSubview(makeButton("Elimina", NSRect(x: 162, y: 115, width: 66, height: 28), self, #selector(deleteAlbum)))
        content.addSubview(makeButton("▲", NSRect(x: 233, y: 115, width: 36, height: 28), self, #selector(albumUp)))
        content.addSubview(makeButton("▼", NSRect(x: 274, y: 115, width: 36, height: 28), self, #selector(albumDown)))

        // Foto dell'album
        let photosScroll = NSScrollView(frame: NSRect(x: 320, y: 150, width: 870, height: 600))
        photosScroll.autoresizingMask = [.width, .height]
        let thumbCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("thumb"))
        thumbCol.title = "Anteprima"
        thumbCol.width = 120
        let cell = NSImageCell()
        cell.imageScaling = .scaleProportionallyUpOrDown
        thumbCol.dataCell = cell
        let infoCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("info"))
        infoCol.title = "Foto"
        infoCol.width = 300
        photosTable.addTableColumn(thumbCol)
        photosTable.addTableColumn(infoCol)
        photosTable.rowHeight = 90
        configure(photosTable, photosScroll)
        content.addSubview(photosScroll)

        content.addSubview(makeButton("Aggiungi foto…", NSRect(x: 320, y: 115, width: 130, height: 28), self, #selector(addPhotos)))
        content.addSubview(makeButton("Rimuovi", NSRect(x: 455, y: 115, width: 80, height: 28), self, #selector(removePhoto)))
        content.addSubview(makeButton("▲ Su", NSRect(x: 540, y: 115, width: 60, height: 28), self, #selector(photoUp)))
        content.addSubview(makeButton("▼ Giù", NSRect(x: 605, y: 115, width: 60, height: 28), self, #selector(photoDown)))

        // Impostazioni del catalogo
        content.addSubview(makeLabel("Titolo:", NSRect(x: 10, y: 72, width: 90, height: 20)))
        titleField = NSTextField(frame: NSRect(x: 105, y: 70, width: 300, height: 24))
        titleField.target = self
        titleField.action = #selector(settingsChanged)
        content.addSubview(titleField)

        content.addSubview(makeLabel("Sottotitolo:", NSRect(x: 415, y: 72, width: 90, height: 20)))
        subtitleField = NSTextField(frame: NSRect(x: 510, y: 70, width: 300, height: 24))
        subtitleField.target = self
        subtitleField.action = #selector(settingsChanged)
        content.addSubview(subtitleField)

        content.addSubview(makeLabel("Formato:", NSRect(x: 820, y: 72, width: 70, height: 20)))
        formatPopup = NSPopUpButton(frame: NSRect(x: 895, y: 68, width: 160, height: 26), pullsDown: false)
        formatPopup.addItems(withTitles: PDFExporter.formats.map { $0.name })
        formatPopup.target = self
        formatPopup.action = #selector(settingsChanged)
        content.addSubview(formatPopup)

        let families = NSFontManager.shared.availableFontFamilies
        content.addSubview(makeLabel("Font titoli:", NSRect(x: 10, y: 32, width: 90, height: 20)))
        titleFontBox = NSComboBox(frame: NSRect(x: 105, y: 30, width: 300, height: 26))
        titleFontBox.addItems(withObjectValues: families)
        titleFontBox.numberOfVisibleItems = 15
        titleFontBox.target = self
        titleFontBox.action = #selector(settingsChanged)
        content.addSubview(titleFontBox)

        content.addSubview(makeLabel("Font testo:", NSRect(x: 415, y: 32, width: 90, height: 20)))
        bodyFontBox = NSComboBox(frame: NSRect(x: 510, y: 30, width: 300, height: 26))
        bodyFontBox.addItems(withObjectValues: families)
        bodyFontBox.numberOfVisibleItems = 15
        bodyFontBox.target = self
        bodyFontBox.action = #selector(settingsChanged)
        content.addSubview(bodyFontBox)

        content.addSubview(makeLabel("Foto/pagina:", NSRect(x: 820, y: 32, width: 70, height: 20)))
        perPagePopup = NSPopUpButton(frame: NSRect(x: 895, y: 28, width: 70, height: 26), pullsDown: false)
        perPagePopup.addItems(withTitles: ["1", "2", "4", "6"])
        perPagePopup.target = self
        perPagePopup.action = #selector(settingsChanged)
        content.addSubview(perPagePopup)

        let export = makeButton("Esporta PDF…", NSRect(x: 1040, y: 28, width: 150, height: 32), self, #selector(exportPDF))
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
        if tableView === albumsTable { return lib.data.albums.count }
        if let i = selectedAlbumIndex { return lib.data.albums[i].photos.count }
        return 0
    }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        if tableView === albumsTable {
            guard row < lib.data.albums.count else { return nil }
            let a = lib.data.albums[row]
            return "\(row + 1). \(a.name)  (\(a.photos.count))"
        }
        guard let i = selectedAlbumIndex, row < lib.data.albums[i].photos.count else { return nil }
        let p = lib.data.albums[i].photos[row]
        if tableColumn?.identifier.rawValue == "thumb" { return thumbnail(p.id) }
        return "Foto \(row + 1)"
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        if (notification.object as AnyObject) === albumsTable {
            photosTable.reloadData()
        }
    }

    func thumbnail(_ id: String) -> NSImage? {
        if let t = thumbs[id] { return t }
        guard let cg = ImageTools.load(lib.photoURL(id), maxPixel: 200) else { return nil }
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
        photosTable.reloadData()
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

    @objc func removePhoto() {
        guard let ai = selectedAlbumIndex else { return }
        let r = photosTable.selectedRow
        guard r >= 0, r < lib.data.albums[ai].photos.count else { return }
        let p = lib.data.albums[ai].photos.remove(at: r)
        try? FileManager.default.removeItem(at: lib.photoURL(p.id))
        thumbs[p.id] = nil
        reloadAll(selectAlbum: ai)
    }

    func movePhoto(_ delta: Int) {
        guard let ai = selectedAlbumIndex else { return }
        let r = photosTable.selectedRow
        let j = r + delta
        guard r >= 0, j >= 0, j < lib.data.albums[ai].photos.count else { return }
        lib.data.albums[ai].photos.swapAt(r, j)
        reloadAll(selectAlbum: ai)
        photosTable.selectRowIndexes(IndexSet(integer: j), byExtendingSelection: false)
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
