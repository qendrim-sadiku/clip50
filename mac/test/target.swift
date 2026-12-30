// A window with a text field, to paste into. Writes what it holds to the file given.
import AppKit
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let menu = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
item.submenu = edit; menu.addItem(item); app.mainMenu = menu
let window = NSWindow(contentRect: NSRect(x: 700, y: 100, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
let text = NSTextView(frame: window.contentView!.bounds)
window.contentView!.addSubview(text)
window.makeKeyAndOrderFront(nil); window.makeFirstResponder(text)
app.activate(ignoringOtherApps: true)
Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
    try? text.string.write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
}
app.run()
