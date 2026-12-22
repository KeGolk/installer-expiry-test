// Waits until one of the given programs shows a window, then prints the words and buttons in it.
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

func walk(_ element: AXUIElement, _ depth: Int, _ found: inout [String]) {
    let role = value(element, "AXRole") as? String ?? ""
    switch role {
    case "AXWindow", "AXSheet": found.append("[\(role)] \(text(element, ["AXTitle"]) ?? "")")
    case "AXStaticText", "AXTextArea": if let words = text(element, ["AXValue", "AXTitle"]) { found.append(words) }
    case "AXButton", "AXCheckBox", "AXRadioButton":
        if let words = text(element, ["AXTitle", "AXDescription"]) {
            let on = value(element, "AXEnabled") as? Bool ?? true
            found.append("(\(words))\(on ? "" : " greyed out")")
        }
    default: break
    }
    if depth < 14 { for child in value(element, "AXChildren") as? [AXUIElement] ?? [] { walk(child, depth + 1, &found) } }
}

func look(_ ids: [String]) -> [String] {
    var found: [String] = []
    for app in NSWorkspace.shared.runningApplications where ids.contains(app.bundleIdentifier ?? "") {
        let windows = value(AXUIElementCreateApplication(app.processIdentifier), "AXWindows") as? [AXUIElement] ?? []
        if !windows.isEmpty { found.append("\(app.bundleIdentifier ?? "?"):") }
        for window in windows { walk(window, 0, &found) }
    }
    return found
}

let ids = Array(CommandLine.arguments.dropFirst(2))
let end = Date().addingTimeInterval(Double(CommandLine.arguments[1]) ?? 20)
let began = Date()
if !AXIsProcessTrusted() { print("not allowed to read windows") }
while look(ids).isEmpty && Date() < end && Date() >= began.addingTimeInterval(-1) {
    RunLoop.current.run(until: Date().addingTimeInterval(0.5))
}
RunLoop.current.run(until: Date().addingTimeInterval(3))  // let the window finish drawing
let words = look(ids)
print(words.isEmpty ? "no window" : words.joined(separator: "\n"))
let screen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
print("Programs with a window: " + Set(screen.compactMap { $0[kCGWindowOwnerName as String] as? String }).sorted().joined(separator: ", "))
