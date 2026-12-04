import AppKit
import ApplicationServices
import CryptoKit
import Foundation

// Hold witness: test material for docs/verification/hold-probe.md. It posts no
// event and shares no code with the keystroke probe, so it can witness what the
// probe's posts do.
//
// usage: HoldWitness watch <directory> <max seconds>
//        HoldWitness state
//        HoldWitness tab <pid> <state file> record|compare
//
// `watch` samples the session keyboard state, the HID system state and the
// front app every 10 ms. It writes <directory>/ready.json when it starts. It
// stops when <directory>/stop exists or when the seconds pass, and then it
// writes <directory>/witness.json. That answer says when the watch began and
// ended, what ended it, whether either state ever held Control, and each change
// of the front app. A caller compares those times with the time of the post, so
// a watch that did not span the post is visible.
//
// `state` reads the two keyboard states and the front app once.
//
// `tab` reads, through Accessibility, a fingerprint of the front tab of an app:
// the title of its focused window, and the index and frame of the selected tab
// element when the window exposes tab elements. `record` keeps the fingerprint
// in the state file. `compare` reports whether the fingerprint now differs from
// the recorded one. The fingerprint is an HMAC with a random key that lives
// beside the state file, so neither file holds a title, and the answer never
// prints one. It only reads: it sets no attribute and performs no action.

func flags(_ state: CGEventSourceStateID) -> [String: Any] {
    let held = CGEventSource.flagsState(state).intersection([.maskControl, .maskShift, .maskAlternate, .maskCommand])
    return ["flags": Int(held.rawValue), "control": held.contains(.maskControl),
            "controlKeyDown": CGEventSource.keyState(state, key: 59)]
}

func frontApp() -> [String: Any] {
    guard let app = NSWorkspace.shared.frontmostApplication else { return [:] }
    return ["pid": Int(app.processIdentifier), "name": app.localizedName ?? "", "bundle": app.bundleIdentifier ?? ""]
}

func emit(_ answer: [String: Any], to path: String? = nil) {
    let data = try! JSONSerialization.data(withJSONObject: answer, options: [.sortedKeys])
    let line = String(decoding: data, as: UTF8.self)
    if let path {
        try! (line + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    } else {
        print(line)
    }
}

// MARK: - watch

func watch(_ directory: String, _ seconds: Double) {
    try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    let stopFile = directory + "/stop"
    let began = Date()
    var samples = 0
    var sessionControl = false
    var hidControl = false
    var sessionMax = 0
    var hidMax = 0
    var fronts: [[String: Any]] = []
    var lastFront = -1
    emit(["began": began.timeIntervalSince1970, "trusted": AXIsProcessTrusted()], to: directory + "/ready.json")
    var endedBy = "timeout"
    while Date().timeIntervalSince(began) < seconds {
        // The run loop delivers the workspace notifications that keep the front
        // app current.
        RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        samples += 1
        let session = CGEventSource.flagsState(.combinedSessionState)
        let hid = CGEventSource.flagsState(.hidSystemState)
        if session.contains(.maskControl) || CGEventSource.keyState(.combinedSessionState, key: 59) {
            sessionControl = true
        }
        if hid.contains(.maskControl) || CGEventSource.keyState(.hidSystemState, key: 59) { hidControl = true }
        sessionMax |= Int(session.intersection([.maskControl, .maskShift, .maskAlternate, .maskCommand]).rawValue)
        hidMax |= Int(hid.intersection([.maskControl, .maskShift, .maskAlternate, .maskCommand]).rawValue)
        let front = frontApp()
        let pid = front["pid"] as? Int ?? 0
        if pid != lastFront {
            var change = front
            change["time"] = Date().timeIntervalSince1970
            fronts.append(change)
            lastFront = pid
        }
        if FileManager.default.fileExists(atPath: stopFile) {
            endedBy = "stop"
            break
        }
    }
    emit(["began": began.timeIntervalSince1970, "ended": Date().timeIntervalSince1970, "endedBy": endedBy,
          "samples": samples, "sessionControl": sessionControl, "hidControl": hidControl,
          "sessionFlagsSeen": sessionMax, "hidFlagsSeen": hidMax, "fronts": fronts],
         to: directory + "/witness.json")
}

// MARK: - tab

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func frame(_ element: AXUIElement) -> [Int] {
    var point = CGPoint.zero
    var size = CGSize.zero
    if let value = attribute(element, kAXPositionAttribute) { AXValueGetValue(value as! AXValue, .cgPoint, &point) }
    if let value = attribute(element, kAXSizeAttribute) { AXValueGetValue(value as! AXValue, .cgSize, &size) }
    return [Int(point.x), Int(point.y), Int(size.width), Int(size.height)]
}

/// The tab elements of a window, in tree order. The walk skips the content of
/// web areas, and it stops at a depth of 25 or after 4000 elements.
func tabElements(_ window: AXUIElement) -> [AXUIElement] {
    var tabs: [AXUIElement] = []
    var visited = 0
    func walk(_ element: AXUIElement, _ depth: Int) {
        visited += 1
        guard depth < 25, visited < 4000 else { return }
        let role = attribute(element, kAXRoleAttribute) as? String ?? ""
        let subrole = attribute(element, kAXSubroleAttribute) as? String ?? ""
        if role == "AXWebArea" { return }
        if role == "AXTab" || subrole == "AXTabButton" || (role == "AXRadioButton" && depth > 1) {
            tabs.append(element)
        }
        for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(child, depth + 1) }
    }
    walk(window, 0)
    return tabs
}

func isSelected(_ element: AXUIElement) -> Bool {
    if let selected = attribute(element, kAXSelectedAttribute) as? Bool, selected { return true }
    return (attribute(element, kAXValueAttribute) as? NSNumber)?.intValue == 1
}

func tab(_ pid: pid_t, _ statePath: String, _ mode: String) {
    let app = AXUIElementCreateApplication(pid)
    var answer: [String: Any] = ["command": "tab", "mode": mode, "pid": Int(pid), "trusted": AXIsProcessTrusted()]
    guard let window = attribute(app, kAXFocusedWindowAttribute) ?? attribute(app, kAXMainWindowAttribute) else {
        answer["window"] = false
        emit(answer)
        exit(1)
    }
    let windowElement = window as! AXUIElement
    let title = attribute(windowElement, kAXTitleAttribute) as? String ?? ""
    let tabs = tabElements(windowElement)
    let selected = tabs.firstIndex(where: isSelected)
    let selectedFrame = selected.map { frame(tabs[$0]) } ?? []
    answer["window"] = true
    answer["titlePresent"] = !title.isEmpty
    answer["tabs"] = tabs.count
    answer["selectedIndex"] = selected ?? NSNull()
    let keyPath = statePath + ".key"
    if mode == "record" {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        FileManager.default.createFile(atPath: keyPath, contents: Data(bytes), attributes: [.posixPermissions: 0o600])
    }
    guard let key = FileManager.default.contents(atPath: keyPath) else {
        answer["error"] = "no key: record first"
        emit(answer)
        exit(1)
    }
    let material = Data((title + "\u{1f}" + String(selected ?? -1) + "\u{1f}" + selectedFrame.map(String.init).joined(separator: ",")).utf8)
    let mac = HMAC<SHA256>.authenticationCode(for: material, using: SymmetricKey(data: key))
    let fingerprint = Data(mac).base64EncodedString()
    if mode == "record" {
        FileManager.default.createFile(atPath: statePath, contents: Data(fingerprint.utf8),
                                       attributes: [.posixPermissions: 0o600])
    } else {
        let recorded = FileManager.default.contents(atPath: statePath).map { String(decoding: $0, as: UTF8.self) }
        answer["changed"] = recorded != fingerprint
    }
    answer["time"] = Date().timeIntervalSince1970
    emit(answer)
}

// MARK: - main

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "watch" where arguments.count == 3:
    guard let seconds = Double(arguments[2]) else { exit(2) }
    watch(arguments[1], seconds)
case "state" where arguments.count == 1:
    emit(["session": flags(.combinedSessionState), "hid": flags(.hidSystemState), "front": frontApp(),
          "time": Date().timeIntervalSince1970])
case "tab" where arguments.count == 4 && ["record", "compare"].contains(arguments[3]):
    guard let pid = pid_t(arguments[1]) else { exit(2) }
    tab(pid, arguments[2], arguments[3])
default:
    FileHandle.standardError.write(
        Data("usage: HoldWitness watch <dir> <seconds> | state | tab <pid> <state file> record|compare\n".utf8))
    exit(2)
}
