public indirect enum MenuEntry: Sendable {
    case command(String, symbol: String)
    case system(String)
    case submenu(Text, symbol: String, [MenuEntry])
    case separator
}

public struct MenuSection: Sendable {
    public let title: Text
    public let entries: [MenuEntry]
}

public enum MenuLayout {
    public static let menus: [MenuSection] = [
        MenuSection(title: Text("Nada"), entries: [
            .system("about"),
            .system("updates"),
            .separator,
            .command("settings", symbol: "gearshape"),
            .command("open_config", symbol: "doc.text"),
            .command("reload_config", symbol: "arrow.triangle.2.circlepath"),
            .command("default_browser", symbol: "checkmark.seal"),
            .separator,
            .system("hide"),
            .system("hideOthers"),
            .system("showAll"),
            .separator,
            .system("quit"),
        ]),
        MenuSection(title: Strings.fileMenu, entries: [
            .command("new_tab", symbol: "plus.rectangle"),
            .command("new_window", symbol: "macwindow.badge.plus"),
            .command("new_private_window", symbol: "eye.slash"),
            .command("open_location", symbol: "link"),
            .command("reopen_tab", symbol: "arrow.uturn.backward"),
            .separator,
            .command("split_right", symbol: "rectangle.righthalf.inset.filled"),
            .command("split_down", symbol: "rectangle.bottomhalf.inset.filled"),
            .separator,
            .command("bookmark_page", symbol: "star"),
            .command("print", symbol: "printer"),
            .separator,
            .command("close", symbol: "xmark"),
        ]),
        MenuSection(title: Strings.editMenu, entries: [
            .system("undo"),
            .system("redo"),
            .separator,
            .system("cut"),
            .system("copy"),
            .system("paste"),
            .system("selectAll"),
            .command("copy_url", symbol: "doc.on.doc"),
            .separator,
            .submenu(Strings.findSubmenu, symbol: "text.page.badge.magnifyingglass", [
                .command("find", symbol: "magnifyingglass"),
                .command("find_next", symbol: "chevron.down"),
                .command("find_previous", symbol: "chevron.up"),
            ]),
        ]),
        MenuSection(title: Strings.viewMenu, entries: [
            .command("reload", symbol: "arrow.clockwise"),
            .command("reader_mode", symbol: "doc.plaintext"),
            .command("pause_media", symbol: "speaker.slash"),
            .command("fill_video", symbol: "arrow.up.backward.and.arrow.down.forward.rectangle"),
            .command("picture_in_picture", symbol: "pip.enter"),
            .command("faster_video", symbol: "hare"),
            .command("slower_video", symbol: "tortoise"),
            .separator,
            .command("reset_zoom", symbol: "textformat.size"),
            .command("zoom_in", symbol: "textformat.size.larger"),
            .command("zoom_out", symbol: "textformat.size.smaller"),
            .separator,
            .command("palette", symbol: "filemenu.and.selection"),
            .command("bookmarks", symbol: "book"),
            .command("downloads", symbol: "arrow.down.circle"),
            .separator,
            .command("dev_tools", symbol: "scope"),
        ]),
        MenuSection(title: Strings.historyMenu, entries: [
            .command("back", symbol: "chevron.left"),
            .command("forward", symbol: "chevron.right"),
            .separator,
            .command("clear_history", symbol: "trash"),
            .command("clear_site_data", symbol: "trash.slash"),
            .command("site_permissions", symbol: "video"),
        ]),
        MenuSection(title: Strings.windowMenu, entries: [
            .system("minimize"),
            .system("zoom"),
            .command("fullscreen", symbol: "arrow.up.left.and.arrow.down.right"),
            .command("cycle_window_size", symbol: "macwindow"),
            .separator,
            .command("previous_tab", symbol: "chevron.left.square"),
            .command("next_tab", symbol: "chevron.right.square"),
            .command("move_tab_left", symbol: "arrow.left.square"),
            .command("move_tab_right", symbol: "arrow.right.square"),
            .command("duplicate_tab", symbol: "plus.square.on.square"),
            .submenu(Strings.goToTabSubmenu, symbol: "number.square", (1...9).map { .command("goto_tab:\($0)", symbol: "\($0).square") }),
            .separator,
            .command("zoom_pane", symbol: "arrow.up.left.and.arrow.down.right.square"),
            .command("focus_previous", symbol: "chevron.left.2"),
            .command("focus_next", symbol: "chevron.right.2"),
            .submenu(Strings.goToPaneSubmenu, symbol: "rectangle.split.2x2", [
                .command("focus_up", symbol: "arrow.up"),
                .command("focus_down", symbol: "arrow.down"),
                .command("focus_left", symbol: "arrow.left"),
                .command("focus_right", symbol: "arrow.right"),
            ]),
            .submenu(Strings.moveDividerSubmenu, symbol: "arrow.left.and.right", [
                .command("equalize_panes", symbol: "equal"),
                .separator,
                .command("resize_up", symbol: "arrow.up.to.line"),
                .command("resize_down", symbol: "arrow.down.to.line"),
                .command("resize_left", symbol: "arrow.left.to.line"),
                .command("resize_right", symbol: "arrow.right.to.line"),
            ]),
        ]),
        MenuSection(title: Strings.helpMenu, entries: [
            .command("guide", symbol: "graduationcap"),
            .system("support"),
        ]),
    ]
}
