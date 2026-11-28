import AppKit
import ApplicationServices

// Menu witness: test material for docs/verification/app-menus-vm.md, run only
// inside a VM. It watches one app while the app menu probe reads or presses, and
// it shares no code with the probe.
//
// usage: MenuWitness watch <pid> <directory>
//
// It writes <directory>/ready.json when it watches, and it watches until the file
// <directory>/stop exists or 900 seconds pass. Then it writes
// <directory>/witness.json. Its `stoppedBy` says which of the two ended the
// watch, so a caller can tell a quiet watch from one that had already ended. Three sources answer whether a menu opened and whether
// the front app changed:
//
//   - The Accessibility notifications of the app: AXMenuOpened, AXMenuClosed,
//     AXMenuItemSelected, AXApplicationActivated, AXApplicationDeactivated,
//     AXFocusedWindowChanged and AXWindowCreated (AXNotificationConstants.h).
//   - The window server's on-screen list, sampled every 50 ms. An open menu is a
//     window at kCGPopUpMenuWindowLevel (CGWindowLevel.h). The witness reports
//     each such window that the first sample did not hold.
//   - The front app, from NSWorkspace and from the front window at layer 0 of
//     the same list, at each sample.

var notifications: [[String: Any]] = []
let watched = [
    kAXMenuOpenedNotification, kAXMenuClosedNotification, kAXMenuItemSelectedNotification,
    kAXApplicationActivatedNotification, kAXApplicationDeactivatedNotification,
    kAXFocusedWindowChangedNotification, kAXWindowCreatedNotification,
]

func stamp() -> Double { Date().timeIntervalSince1970 }

func onScreen() -> [[String: Any]] {
    CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
}

let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))

/// The on-screen windows at the menu level, by window number.
func menuWindows() -> [Int: [String: Any]] {
    var found: [Int: [String: Any]] = [:]
    for info in onScreen() where (info[kCGWindowLayer as String] as? Int) == menuLevel {
        guard let number = info[kCGWindowNumber as String] as? Int else { continue }
        found[number] = [
            "windowNumber": number, "pid": info[kCGWindowOwnerPID as String] ?? NSNull(),
            "owner": info[kCGWindowOwnerName as String] ?? NSNull(),
        ]
    }
    return found
}

/// The front app twice: as NSWorkspace names it, and as the owner of the front
/// window at layer 0.
func frontNow() -> String {
    let workspace = NSWorkspace.shared.frontmostApplication
    let window = onScreen().first { ($0[kCGWindowLayer as String] as? Int) == 0 }
    let owner = window?[kCGWindowOwnerName as String] as? String ?? "-"
    return "\(workspace?.localizedName ?? "-")|\(owner)"
}

let arguments = CommandLine.arguments
guard arguments.count == 4, arguments[1] == "watch", let pid = pid_t(arguments[2]) else {
    FileHandle.standardError.write(Data("usage: MenuWitness watch <pid> <directory>\n".utf8))
    exit(2)
}
let directory = URL(fileURLWithPath: arguments[3], isDirectory: true)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

let app = AXUIElementCreateApplication(pid)
var observer: AXObserver?
let created = AXObserverCreate(pid, { _, element, name, _ in
    var title: AnyObject?
    AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title)
    var role: AnyObject?
    AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
    notifications.append(["name": name as String, "role": role as? String ?? "", "title": title as? String ?? "",
                          "time": stamp()])
}, &observer)
var registrations: [String: Int] = [:]
if let observer {
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    for name in watched {
        registrations[name] = Int(AXObserverAddNotification(observer, app, name as CFString, nil).rawValue)
    }
}

let baseline = menuWindows()
var newMenuWindows: [Int: [String: Any]] = [:]
var fronts: [[String: Any]] = []
func sample() {
    for (number, window) in menuWindows() where baseline[number] == nil && newMenuWindows[number] == nil {
        var window = window
        window["firstSeen"] = stamp()
        newMenuWindows[number] = window
    }
    let front = frontNow()
    if fronts.last?["front"] as? String != front { fronts.append(["front": front, "time": stamp()]) }
}

sample()
let began = stamp()
try Data("{\"trusted\": \(AXIsProcessTrusted()), \"began\": \(began)}\n".utf8)
    .write(to: directory.appendingPathComponent("ready.json"))
let stop = directory.appendingPathComponent("stop").path
var samples = 0
let limit = 900.0
while !FileManager.default.fileExists(atPath: stop), stamp() - began < limit {
    CFRunLoopRunInMode(.defaultMode, 0.05, false)
    sample()
    samples += 1
}
let answer: [String: Any] = [
    "pid": Int(pid), "trusted": AXIsProcessTrusted(), "observerAXError": Int(created.rawValue),
    "registrationAXErrors": registrations, "began": began, "ended": stamp(), "samples": samples,
    "stoppedBy": FileManager.default.fileExists(atPath: stop) ? "stop" : "limit", "menuLevel": menuLevel, "baselineMenuWindows": baseline.count,
    "newMenuWindows": Array(newMenuWindows.values), "notifications": notifications, "fronts": fronts,
]
try JSONSerialization.data(withJSONObject: answer, options: [.sortedKeys])
    .write(to: directory.appendingPathComponent("witness.json"))
