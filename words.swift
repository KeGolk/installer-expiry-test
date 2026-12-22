// Waits until one of the given programs shows a window and is done verifying the file, prints the words
// and buttons in it, then clicks Continue once, if there is such a button, and prints what comes next.
// Usage: words SECONDS BUNDLE-ID...
import AppKit
import ApplicationServices

func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var out: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &out) == .success ? out : nil
}

func text(_ element: AXUIElement, _ names: [String]) -> String? {
    names.lazy.compactMap { value(element, $0) as? String }.first { !$0.isEmpty }
}

func children(_ element: AXUIElement) -> [AXUIElement] { value(element, "AXChildren") as? [AXUIElement] ?? [] }

func walk(_ element: AXUIElement, _ depth: Int, _ above: CFTypeRef?, _ found: inout [String]) {
    let role = value(element, "AXRole") as? String ?? "", main = value(element, "AXDefaultButton") ?? above  // the blue button, the one that Return presses
    switch role {
    case "AXWindow", "AXSheet": found.append("[\(role)] \(text(element, ["AXTitle"]) ?? "")")
    case "AXStaticText", "AXTextArea": if let words = text(element, ["AXValue", "AXTitle"]) { found.append(String(words.prefix(300))) }
    case "AXButton", "AXCheckBox", "AXRadioButton":
        if let words = text(element, ["AXTitle", "AXDescription"]) {
            let on = value(element, "AXEnabled") as? Bool ?? true
            found.append("(\(words))\(on ? "" : " greyed out")\(main.map { CFEqual($0, element) } == true ? " blue" : "")")
        }
    default: break
    }
    if depth < 14 { for child in children(element) { walk(child, depth + 1, main, &found) } }
}

/// What the round buttons say about themselves. Installer gives the ones for the place no title.
func round(_ element: AXUIElement, _ depth: Int, _ found: inout [String]) {
    if value(element, "AXRole") as? String == "AXRadioButton" {
        var names: CFArray?
        AXUIElementCopyAttributeNames(element, &names)
        found.append((names as? [String] ?? []).compactMap { name in
            let all = value(element, name)
            return (all as? String ?? (all as? NSNumber)?.stringValue).map { "\(name) \($0)" }
        }.joined(separator: ", "))
    }
    if depth < 14 { for child in children(element) { round(child, depth + 1, &found) } }
}

func button(_ element: AXUIElement, _ title: String, _ depth: Int = 0) -> AXUIElement? {
    if value(element, "AXRole") as? String == "AXButton", text(element, ["AXTitle", "AXDescription"]) == title { return element }
    return depth < 14 ? children(element).lazy.compactMap { button($0, title, depth + 1) }.first : nil
}

func windows(_ ids: [String]) -> [(String, [AXUIElement])] {
    NSWorkspace.shared.runningApplications.compactMap { app in
        guard let id = app.bundleIdentifier, ids.contains(id),
              let open = value(AXUIElementCreateApplication(app.processIdentifier), "AXWindows") as? [AXUIElement], !open.isEmpty
        else { return nil }
        return (id, open)
    }
}

func words(_ ids: [String]) -> String {
    var found: [String] = []
    for (id, open) in windows(ids) {
        found.append("Shown by \(id):")
        for window in open { walk(window, 0, nil, &found) }
    }
    return found.isEmpty ? "no window" : found.joined(separator: "\n")
}

/// Where everything stands in the window: left edge, top edge, width and height, counted from the window's top left corner.
func places(_ ids: [String]) -> String {
    var found: [String] = []
    func look(_ element: AXUIElement, _ depth: Int, _ corner: CGPoint) {
        let role = value(element, "AXRole") as? String ?? ""
        var corner = corner, point = CGPoint.zero, size = CGSize.zero
        if let at = value(element, "AXPosition"), let box = value(element, "AXSize"),
           AXValueGetValue(at as! AXValue, .cgPoint, &point), AXValueGetValue(box as! AXValue, .cgSize, &size) {
            if role == "AXWindow" { corner = point }
            let words = text(element, ["AXTitle", "AXValue", "AXDescription"]) ?? ""
            found.append("\(Int(point.x - corner.x)) \(Int(point.y - corner.y)) \(Int(size.width)) \(Int(size.height)) \(role) \(words.prefix(30).replacingOccurrences(of: "\n", with: " "))")
        }
        if depth < 14 { for child in children(element) { look(child, depth + 1, corner) } }
    }
    for (_, open) in windows(ids) { for window in open { look(window, 0, .zero) } }
    return found.joined(separator: "\n")
}

func pause(_ seconds: Double) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }

let ids = Array(CommandLine.arguments.dropFirst(2))
var tries = Int((Double(CommandLine.arguments[1]) ?? 20) * 2)
if !AXIsProcessTrusted() { print("not allowed to read windows") }
func wait() {
    while tries > 0, windows(ids).isEmpty || words(ids).contains("Verifying “") { pause(0.5); tries -= 1 }
    pause(3)  // let the window finish drawing
}
wait()
if words(ids).contains("Verifying “") { wait() }  // it came up late
if let name = ProcessInfo.processInfo.environment["CLICK"] {  // with the mouse, twice, in case the first click only brings the window to the front
    var point = CGPoint.zero, size = CGSize.zero
    if let thing = windows(ids).lazy.flatMap({ $0.1 }).compactMap({ button($0, name) }).first, let at = value(thing, "AXPosition"), let box = value(thing, "AXSize"),
       AXValueGetValue(at as! AXValue, .cgPoint, &point), AXValueGetValue(box as! AXValue, .cgSize, &size) {
        let middle = CGPoint(x: point.x + size.width / 2, y: point.y + size.height / 2)
        for _ in 1...2 {
            for kind in [CGEventType.leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: middle, mouseButton: .left)?.post(tap: .cghidEventTap) }
            pause(2)
        }
    } else { print("nothing here is called \(name)") }
}
print(words(ids))
let stands = places(ids)
var later = ""
let only = ProcessInfo.processInfo.environment["ONLY_LOOK"] != nil  // the page as it is, without a click
if !only, let next = windows(ids).lazy.flatMap({ $0.1 }).compactMap({ button($0, "Continue") }).first {
    AXUIElementPerformAction(next, "AXPress" as CFString)
    pause(3)
    print("\nAfter a click on Continue:\n" + words(ids))
    later = places(ids)
}
let screen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
print("\nPrograms with a window: " + Set(screen.compactMap { $0[kCGWindowOwnerName as String] as? String }).sorted().joined(separator: ", "))
print("\nWhere things stand\(only ? "" : " in the first window"), as left, top, width, height:\n" + stands)
if !later.isEmpty { print("\nWhere things stand after the click on Continue:\n" + later) }
var choices: [String] = []
for (_, open) in windows(ids) { for window in open { round(window, 0, &choices) } }
if !choices.isEmpty { print("\nThe round buttons:\n" + choices.joined(separator: "\n")) }
