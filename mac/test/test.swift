// Drives the real Clip50.app: copies, presses keys, clicks, and looks at the results.
// Usage: test CLIP50_PROGRAM TARGET_PROGRAM OUTPUT_FOLDER
import AppKit
let program = CommandLine.arguments[1], targetProgram = CommandLine.arguments[2], out = CommandLine.arguments[3]
let home = NSTemporaryDirectory() + "clip50-home-\(getpid())"
let data = home + "/Library/Application Support/Clip50", typed = home + "/typed.txt"
let agent = home + "/Library/LaunchAgents/clip50.plist"
let files = FileManager.default, board = NSPasteboard.general
try! files.createDirectory(atPath: home, withIntermediateDirectories: true)
setvbuf(stdout, nil, _IOLBF, 0)
var failed = 0
func nap(_ s: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: s)) }
func ok<T: Equatable>(_ name: String, _ got: T, _ want: T) {
    if got == want { print("PASS \(name)") } else { failed += 1; print("FAIL \(name): got [\(got)] want [\(want)]") }
}
func start(_ path: String, _ args: [String]) -> Process {
    let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
    p.environment = ProcessInfo.processInfo.environment.merging(["HOME": home]) { $1 }
    try! p.run(); return p
}
func items() -> [[String: Any]] {
    guard let d = files.contents(atPath: data + "/history.json"), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [] }
    return j["items"] as? [[String: Any]] ?? []
}
func top() -> String { items().first?["text"] as? String ?? "-" }
func copy(_ s: String) { board.clearContents(); board.setString(s, forType: .string); nap(0.4) }
func pasted() -> String { board.string(forType: .string) ?? "-" }
func field() -> String { (try? String(contentsOfFile: typed, encoding: .utf8)) ?? "-" }
var app = Process()
/// The list's window: number and place, when it is on the screen.
func panel() -> (Int, CGRect)? {
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in all where w[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier {
        let r = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
        if r.height > 300 { return (w[kCGWindowNumber as String] as! Int, r) }
    }
    return nil
}
func shown() -> Bool { panel() != nil }
func key(_ code: UInt16, _ flags: CGEventFlags = []) {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
        e.flags = flags; e.post(tap: .cghidEventTap); nap(0.03)
    }
    nap(0.25)
}
func type(_ s: String) {
    let codes: [Character: UInt16] = ["c": 8, "o": 31, "p": 35, "y": 16, " ": 49, "1": 18, "2": 19, "5": 23]
    for c in s { key(codes[c]!) }
}
func move(_ p: CGPoint) { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap); nap(0.1) }
func click(_ x: Double, _ y: Double) {
    guard let r = panel()?.1 else { print("     no window to click"); return }
    let p = CGPoint(x: r.minX + x, y: r.minY + y); move(p)
    for t in [CGEventType.leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap); nap(0.05) }
    nap(0.3)
}
func shot(_ name: String) {
    guard let n = panel()?.0 else { print("     no window for \(name).png"); return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "-l\(n)", "\(out)/\(name).png"]
    try! p.run(); p.waitUntilExit()
}
let hot: CGEventFlags = [.maskControl, .maskAlternate]
func open() { move(CGPoint(x: 200, y: 120)); key(9, hot); nap(0.3) }

copy("before start")
app = start(program, ["--hidden"]); nap(1.5)
ok("starts hidden", shown(), false)
let target = start(targetProgram, [typed]); nap(1.5)
for i in 0..<60 { copy("copy \(i) ëÇ 😀") }
ok("50 kept", items().count, 50); ok("newest first", top(), "copy 59 ëÇ 😀")
open(); ok("shortcut opens", shown(), true); shot("list")
key(53); ok("Esc closes", shown(), false)
open(); key(125); key(36); nap(0.8)
ok("Enter copies 2nd", pasted(), "copy 58 ëÇ 😀"); ok("Enter closes", shown(), false)
ok("pasted into the app below", field(), "copy 58 ëÇ 😀")
open(); type("copy 25"); shot("search"); key(36); nap(0.8); ok("search", pasted(), "copy 25 ëÇ 😀")
open(); click(150, 150); nap(0.5); ok("click 2nd row", pasted(), "copy 58 ëÇ 😀")
open(); key(51, .maskCommand); ok("Command+Backspace deletes", items().count, 49)
key(9, hot); ok("shortcut again closes", shown(), false)

func png(_ w: Int, _ h: Int, noisy: Bool) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 3, bitsPerPixel: 24)!
    if noisy { arc4random_buf(r.bitmapData!, w * h * 3) } else { for i in 0..<w * h { r.bitmapData![i * 3] = 255; r.bitmapData![i * 3 + 1] = i / w < h / 2 ? 165 : 0; r.bitmapData![i * 3 + 2] = 0 } }
    return r.representation(using: .png, properties: [:])!
}
func image(_ d: Data, _ t: NSPasteboard.PasteboardType) { board.clearContents(); board.setData(d, forType: t); nap(1.5) }
let small = png(800, 300, noisy: false)
image(small, .png); ok("png kept", top(), "Image 800 x 300")
image(NSBitmapImageRep(data: png(640, 480, noisy: false))!.tiffRepresentation!, .tiff); ok("tiff kept", top(), "Image 640 x 480")
image(png(3200, 2600, noisy: true), .png); ok("image over 20 MB ignored", top(), "Image 640 x 480")
let doc = home + "/report ë.docx", second = home + "/b.pdf", large = home + "/large.bin"
try! "small document".write(toFile: doc, atomically: true, encoding: .utf8); try! "second".write(toFile: second, atomically: true, encoding: .utf8)
files.createFile(atPath: large, contents: Data(count: 11_000_000))
func copyFiles(_ paths: [String]) { board.clearContents(); board.writeObjects(paths.map { NSURL(fileURLWithPath: $0) }); nap(0.6) }
copyFiles([doc, second]); ok("2 files kept", top().precomposedStringWithCanonicalMapping, "report ë.docx\nb.pdf")
let before = items().count
copyFiles([large]); ok("file over 10 MB ignored", items().count, before)
copyFiles([home]); ok("folder ignored", items().count, before)
board.clearContents(); board.setString("hunter2", forType: .string); board.setString("", forType: .init("org.nspasteboard.ConcealedType")); nap(0.6)
ok("password copy skipped", items().count, before)
copy("https://example.com/page"); open(); shot("kinds")
try! files.removeItem(atPath: doc); try! files.removeItem(atPath: second)
key(125); key(36); nap(0.8)
let urls = board.readObjects(forClasses: [NSURL.self]) as? [URL] ?? []
ok("files paste after the originals were deleted", urls.map { (try? String(contentsOf: $0, encoding: .utf8)) ?? "?" }, ["small document", "second"])
open(); key(125); key(125); key(125); key(36); nap(0.8); ok("image pasted unchanged", board.data(forType: .png) == small, true)

open(); click(370, 508); shot("settings")
click(334, 116); shot("capture"); key(101, [.maskControl, .maskShift])
let settings = (try? String(contentsOfFile: data + "/settings.json", encoding: .utf8)) ?? "-"
ok("new shortcut saved", settings, "{\"shortcut\":{\"mods\":6,\"key\":120}}")
click(200, 220); ok("sign-in switch on", NSDictionary(contentsOfFile: agent)?["ProgramArguments"] as? [String] ?? [], [program, "--hidden"]); shot("startup")
click(200, 220); ok("sign-in switch off", files.fileExists(atPath: agent), false)
key(53); key(53); open(); ok("old shortcut is free", shown(), false)
key(101, [.maskControl, .maskShift]); nap(0.3); ok("new shortcut opens", shown(), true)
click(370, 508); click(334, 292); ok("Clear asks first", items().count > 0, true); shot("sure"); click(334, 292); ok("Delete all", items().count, 0)
click(334, 364); nap(0.6); ok("Quit", app.isRunning, false)
app = start(program, []); nap(1.5); ok("normal start opens the list", shown(), true); shot("empty")
let mode = (try? files.attributesOfItem(atPath: data)[.posixPermissions] as? Int) ?? 0; ok("only this user can read it", mode, 0o700)
app.terminate(); target.terminate(); try? files.removeItem(atPath: home)
print(failed == 0 ? "ALL PASSED" : "\(failed) FAILED"); exit(failed == 0 ? 0 : 1)
