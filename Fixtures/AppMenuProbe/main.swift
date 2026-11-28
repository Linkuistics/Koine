import AppKit
import ApplicationServices
import Darwin

// App menu probe: test material for docs/verification/app-menus-vm.md. Run it
// only inside a TestAnyware VM. A press that it sends on a host acts in the apps
// of the developer.
//
// usage: AppMenuProbe read <pid> --tree <file> [--out <file>]
//        AppMenuProbe press <pid> <path> [--out <file>]
//        AppMenuProbe serve <directory>
//
// The probe uses public Accessibility only. The macOS SDK headers of HIServices
// (AXAttributeConstants.h, AXActionConstants.h, AXUIElement.h) name each
// attribute and action that it uses.
//
// `read` walks the menu bar of the app: the AXMenuBar attribute of the app
// element, each AXMenuBarItem, the AXMenu under it, and each AXMenuItem and
// submenu in turn. It reads attributes only. It performs no action, so it opens
// no menu. It writes the whole tree to the --tree file and prints a summary: the
// time of the walk, the top-level items, the submenus that list no items, and
// how many items give each attribute.
//
// `press` finds one item by a path of titles, such as "View>Show Path Bar". A
// segment "#n" takes the item at index n, so "#0>About This Mac" names an item
// of the first top-level menu whatever its title. The probe refuses a path that
// matches two items at one level, a disabled item and an item with a submenu.
// Otherwise it performs AXPress on the item, and nothing else.
//
// `serve` holds elements across the steps of a run, as Koine would hold an item
// between a read and a press. It reads commands from files <name>.cmd in the
// directory, with fields separated by tabs, and writes <name>.json:
//
//   hold <group> <pid> <path>   holds every item of the submenu at the path
//   check <group>               reads each held item again, reads the submenu
//                               afresh, and compares the elements with CFEqual
//   press <group> <index>       performs AXPress on one held item
//   stop                        ends the process
//
// Each command prints one JSON line. With --out, it also writes that line to the
// file. Each line says whether this process has Accessibility consent.

func copy(_ element: AXUIElement, _ name: String) -> (AXError, AnyObject?) {
    var value: AnyObject?
    return (AXUIElementCopyAttributeValue(element, name as CFString, &value), value)
}

func children(_ element: AXUIElement) -> [AXUIElement] {
    copy(element, kAXChildrenAttribute).1 as? [AXUIElement] ?? []
}

func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1_000_000 }

/// The attributes the probe reads of each item, in one
/// AXUIElementCopyMultipleAttributeValues call.
let itemAttributes = [
    kAXRoleAttribute, kAXSubroleAttribute, kAXRoleDescriptionAttribute, kAXTitleAttribute,
    kAXEnabledAttribute, kAXMenuItemMarkCharAttribute, kAXMenuItemCmdCharAttribute,
    kAXMenuItemCmdVirtualKeyAttribute, kAXMenuItemCmdGlyphAttribute, kAXMenuItemCmdModifiersAttribute,
    kAXMenuItemPrimaryUIElementAttribute, kAXIdentifierAttribute,
]

/// A JSON form of one attribute value, or the AX error code where the app gave
/// an error. `present` is false for an error, a null and an empty string.
func plain(_ value: AnyObject?) -> (json: Any, present: Bool) {
    guard let value else { return (NSNull(), false) }
    if CFGetTypeID(value) == AXValueGetTypeID() {
        let axValue = value as! AXValue
        if AXValueGetType(axValue) == .axError {
            var error = AXError.success
            AXValueGetValue(axValue, .axError, &error)
            return (["axError": Int(error.rawValue)], false)
        }
        return ("AXValue", true)
    }
    if CFGetTypeID(value) == AXUIElementGetTypeID() { return ("element", true) }
    if value is NSNull { return (NSNull(), false) }
    if let string = value as? String { return (string, !string.isEmpty) }
    if let number = value as? NSNumber {
        if CFGetTypeID(number) == CFBooleanGetTypeID() { return (number.boolValue, true) }
        return (number.intValue, true)
    }
    return (String(describing: value), true)
}

/// The fields of one item, by attribute name, and the names of the attributes
/// that gave a value.
func fields(_ element: AXUIElement) -> (row: [String: Any], present: [String], error: AXError) {
    var values: CFArray?
    let error = AXUIElementCopyMultipleAttributeValues(element, itemAttributes as CFArray, [], &values)
    var row: [String: Any] = [:]
    var present: [String] = []
    let list = values as? [AnyObject] ?? []
    for (index, name) in itemAttributes.enumerated() {
        let (json, has) = plain(index < list.count ? list[index] : nil)
        row[name] = json
        if has { present.append(name) }
    }
    if error != .success { row["copyAXError"] = Int(error.rawValue) }
    return (row, present, error)
}

func title(of element: AXUIElement) -> String { copy(element, kAXTitleAttribute).1 as? String ?? "" }

/// The AXMenu under an item, if the item has one.
func submenu(of element: AXUIElement) -> AXUIElement? {
    children(element).first { (copy($0, kAXRoleAttribute).1 as? String) == kAXMenuRole }
}

struct Walk {
    var itemCount = 0
    var attributeCounts: [String: Int] = [:]
    var emptySubmenus: [String] = []
    var alternates: [[String: Any]] = []
    var primaryIsItself = 0
    var separatorShapes: [String: Int] = [:]
    var errors = 0
}

/// One item and everything under it, as JSON.
func walk(_ element: AXUIElement, path: String, into state: inout Walk) -> [String: Any] {
    let (row, present, error) = fields(element)
    var node = row
    node["path"] = path
    state.itemCount += 1
    if error != .success { state.errors += 1 }
    for name in present { state.attributeCounts[name, default: 0] += 1 }
    let itemTitle = row[kAXTitleAttribute] as? String ?? ""
    if itemTitle.isEmpty {
        let shape = "role=\(row[kAXRoleAttribute] ?? "") subrole=\(row[kAXSubroleAttribute] ?? "") "
            + "enabled=\(row[kAXEnabledAttribute] ?? "")"
        state.separatorShapes[shape, default: 0] += 1
    }
    // Every item names a primary element. An alternate names another item.
    if let primary = copy(element, kAXMenuItemPrimaryUIElementAttribute).1, CFGetTypeID(primary) == AXUIElementGetTypeID() {
        if CFEqual(primary, element) {
            state.primaryIsItself += 1
        } else {
            state.alternates.append(["path": path, "primaryTitle": title(of: primary as! AXUIElement)])
        }
    }
    if let menu = submenu(of: element) {
        let items = children(menu)
        if items.isEmpty { state.emptySubmenus.append(path) }
        node["submenu"] = items.enumerated().map { index, item in
            let name = title(of: item)
            return walk(item, path: path + ">" + (name.isEmpty ? "#\(index)" : name), into: &state)
        }
    }
    return node
}

func application(_ pid: pid_t) -> AXUIElement {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 5)
    return app
}

func menuBar(_ pid: pid_t) -> (AXError, AXUIElement?) {
    let (error, value) = copy(application(pid), kAXMenuBarAttribute)
    return (error, value.map { $0 as! AXUIElement })
}

func front() -> Any {
    guard let app = NSWorkspace.shared.frontmostApplication else { return NSNull() }
    return ["pid": Int(app.processIdentifier), "name": app.localizedName ?? ""]
}

func name(of pid: pid_t) -> Any { NSRunningApplication(processIdentifier: pid)?.localizedName ?? NSNull() }

/// What identifies one top-level item apart from its title: every attribute
/// name it supports, its identifier, its frame, and the process that owns it.
func describeTopLevel(_ element: AXUIElement, index: Int) -> [String: Any] {
    var names: CFArray?
    AXUIElementCopyAttributeNames(element, &names)
    var owner: pid_t = 0
    AXUIElementGetPid(element, &owner)
    var point = CGPoint.zero
    var size = CGSize.zero
    if let value = copy(element, kAXPositionAttribute).1 { AXValueGetValue(value as! AXValue, .cgPoint, &point) }
    if let value = copy(element, kAXSizeAttribute).1 { AXValueGetValue(value as! AXValue, .cgSize, &size) }
    let menu = submenu(of: element)
    let items = menu.map(children) ?? []
    return [
        "index": index, "title": title(of: element),
        "role": copy(element, kAXRoleAttribute).1 as? String ?? NSNull(),
        "subrole": copy(element, kAXSubroleAttribute).1 as? String ?? NSNull(),
        "identifier": copy(element, kAXIdentifierAttribute).1 as? String ?? NSNull(),
        "attributeNames": (names as? [String] ?? []).sorted(),
        "ownerPid": Int(owner), "frame": [Int(point.x), Int(point.y), Int(size.width), Int(size.height)],
        "hasMenu": menu != nil, "itemCount": items.count,
        "firstItems": items.prefix(3).map(title(of:)),
    ]
}

/// The attribute names that the direct items of each top-level menu support,
/// with the number of items that support each one. Read after the timed walk.
func supportedNames(_ topLevel: [AXUIElement]) -> [String: Int] {
    var counts: [String: Int] = [:]
    for element in topLevel {
        for item in submenu(of: element).map(children) ?? [] {
            var names: CFArray?
            AXUIElementCopyAttributeNames(item, &names)
            for name in names as? [String] ?? [] { counts[name, default: 0] += 1 }
        }
    }
    return counts
}

func read(_ pid: pid_t, treeFile: String) throws -> [String: Any] {
    let frontBefore = front()
    let began = now()
    let (barError, bar) = menuBar(pid)
    var state = Walk()
    var topLevel: [AXUIElement] = []
    var nodes: [[String: Any]] = []
    if let bar {
        topLevel = children(bar)
        nodes = topLevel.enumerated().map { index, element in
            let name = title(of: element)
            return walk(element, path: name.isEmpty ? "#\(index)" : name, into: &state)
        }
    }
    let milliseconds = now() - began
    let described = topLevel.enumerated().map { describeTopLevel($1, index: $0) }
    let tree = ["pid": Int(pid), "name": name(of: pid), "menuBar": nodes] as [String: Any]
    try JSONSerialization.data(withJSONObject: tree, options: [.prettyPrinted, .sortedKeys])
        .write(to: URL(fileURLWithPath: treeFile))
    let topLevelEmpty = described.filter { ($0["itemCount"] as? Int) == 0 }.map { $0["title"]! }
    return [
        "command": "read", "pid": Int(pid), "target": name(of: pid), "menuBarAXError": barError.rawValue,
        "milliseconds": (milliseconds * 10).rounded() / 10, "items": state.itemCount, "itemErrors": state.errors,
        "topLevel": described, "topLevelWithNoItems": topLevelEmpty, "emptySubmenus": state.emptySubmenus,
        "attributeCounts": state.attributeCounts, "supportedNames": supportedNames(topLevel),
        "alternates": state.alternates, "primaryIsItself": state.primaryIsItself, "untitledItemShapes": state.separatorShapes,
        "frontBefore": frontBefore, "frontAfter": front(),
    ]
}

var treePath = "/dev/null"

// MARK: - Press

enum Found {
    case item(AXUIElement, [String: Any])
    case refused(String)
}

/// The item at a path of titles, found level by level in a fresh read.
func find(_ pid: pid_t, _ path: String) -> Found {
    guard let bar = menuBar(pid).1 else { return .refused("the app gives no menu bar") }
    var candidates = children(bar)
    var element: AXUIElement?
    let segments = path.split(separator: ">", omittingEmptySubsequences: false).map(String.init)
    for (depth, segment) in segments.enumerated() {
        if depth > 0 {
            guard let current = element, let menu = submenu(of: current) else {
                return .refused("\(segments[depth - 1]) has no submenu")
            }
            candidates = children(menu)
        }
        if segment.hasPrefix("#"), let index = Int(segment.dropFirst()) {
            guard index < candidates.count else { return .refused("no item at index \(index) for \(segment)") }
            element = candidates[index]
        } else {
            let matches = candidates.filter { title(of: $0) == segment }
            guard matches.count == 1 else { return .refused("\(matches.count) items are titled \(segment)") }
            element = matches[0]
        }
    }
    guard let element else { return .refused("empty path") }
    return .item(element, fields(element).row)
}

func press(_ element: AXUIElement, _ row: [String: Any]) -> [String: Any] {
    var answer: [String: Any] = ["item": row]
    if submenu(of: element) != nil { answer["refused"] = "the item has a submenu"; return answer }
    if (row[kAXEnabledAttribute] as? Bool) != true { answer["refused"] = "the item is not enabled"; return answer }
    AXUIElementSetMessagingTimeout(element, 5)
    let began = now()
    let error = AXUIElementPerformAction(element, kAXPressAction as CFString)
    answer["pressAXError"] = Int(error.rawValue)
    answer["milliseconds"] = ((now() - began) * 10).rounded() / 10
    return answer
}

// MARK: - Serve

var groups: [String: (pid: pid_t, path: String, items: [AXUIElement])] = [:]

/// The submenu items at a path, read afresh.
func items(_ pid: pid_t, _ path: String) -> [AXUIElement]? {
    guard case .item(let element, _) = find(pid, path), let menu = submenu(of: element) else { return nil }
    return children(menu)
}

func held(_ elements: [AXUIElement]) -> [[String: Any]] {
    elements.enumerated().map { index, element in
        var row = fields(element).row
        row["index"] = index
        row["roleAXError"] = Int(copy(element, kAXRoleAttribute).0.rawValue)
        return row
    }
}

func serve(_ words: [String]) -> [String: Any] {
    switch words.first {
    case "hold" where words.count == 4:
        guard let pid = pid_t(words[2]) else { return ["error": "bad pid"] }
        guard let found = items(pid, words[3]) else { return ["error": "no submenu at \(words[3])"] }
        for element in found { AXUIElementSetMessagingTimeout(element, 5) }
        groups[words[1]] = (pid, words[3], found)
        let titles = found.map(title(of:))
        var sameTitle: [[String: Any]] = []
        for (i, a) in found.enumerated() {
            for j in (i + 1)..<found.count where !titles[i].isEmpty && titles[i] == titles[j] {
                sameTitle.append(["indices": [i, j], "title": titles[i], "cfEqual": CFEqual(a, found[j])])
            }
        }
        return ["command": "hold", "group": words[1], "path": words[3], "held": held(found), "sameTitle": sameTitle]
    case "check" where words.count == 2:
        guard let group = groups[words[1]] else { return ["error": "no group \(words[1])"] }
        let fresh = items(group.pid, group.path) ?? []
        let rows: [[String: Any]] = held(group.items).enumerated().map { index, row in
            var row = row
            row["cfEqualFreshIndices"] = fresh.indices.filter { CFEqual(group.items[index], fresh[$0]) }
            return row
        }
        return ["command": "check", "group": words[1], "path": group.path, "held": rows,
                "fresh": fresh.map(title(of:)), "freshCount": fresh.count]
    case "press" where words.count == 3:
        guard let group = groups[words[1]], let index = Int(words[2]), index < group.items.count else {
            return ["error": "no held item \(words[1]) \(words[2])"]
        }
        var answer = press(group.items[index], fields(group.items[index]).row)
        answer["command"] = "press"
        answer["frontBefore"] = front()
        return answer
    default:
        return ["error": "unknown command \(words)"]
    }
}

// MARK: - Main

var arguments = Array(CommandLine.arguments.dropFirst())
var outFile: String?
for flag in ["--out", "--tree"] {
    if let index = arguments.firstIndex(of: flag), index + 1 < arguments.count {
        if flag == "--out" { outFile = arguments[index + 1] } else { treePath = arguments[index + 1] }
        arguments.removeSubrange(index...(index + 1))
    }
}

func usage() -> Never {
    FileHandle.standardError.write(
        Data("usage: AppMenuProbe read <pid> --tree <file> | press <pid> <path> | serve <directory> [--out <file>]\n".utf8))
    exit(2)
}

func emit(_ answer: [String: Any], to file: String?) throws {
    var answer = answer
    answer["trusted"] = AXIsProcessTrusted()
    answer["probePid"] = Int(getpid())
    answer["time"] = Date().timeIntervalSince1970
    let line = String(decoding: try JSONSerialization.data(withJSONObject: answer, options: [.sortedKeys]), as: UTF8.self)
    print(line)
    if let file { try (line + "\n").write(toFile: file, atomically: true, encoding: .utf8) }
}

switch arguments.first {
case "read" where arguments.count == 2:
    guard let pid = pid_t(arguments[1]) else { usage() }
    try emit(try read(pid, treeFile: treePath), to: outFile)
case "press" where arguments.count == 3:
    guard let pid = pid_t(arguments[1]) else { usage() }
    let frontBefore = front()
    var answer: [String: Any]
    switch find(pid, arguments[2]) {
    case .refused(let reason): answer = ["refused": reason]
    case .item(let element, let row): answer = press(element, row)
    }
    answer["command"] = "press"
    answer["pid"] = Int(pid)
    answer["target"] = name(of: pid)
    answer["path"] = arguments[2]
    answer["frontBefore"] = frontBefore
    Thread.sleep(forTimeInterval: 0.5)
    answer["frontAfter"] = front()
    try emit(answer, to: outFile)
case "serve" where arguments.count == 2:
    let directory = URL(fileURLWithPath: arguments[1], isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try emit(["command": "serve"], to: directory.appendingPathComponent("ready.json").path)
    while true {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        for file in files.sorted() where file.hasSuffix(".cmd") {
            let url = directory.appendingPathComponent(file)
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            try? FileManager.default.removeItem(at: url)
            let words = text.trimmingCharacters(in: .newlines).components(separatedBy: "\t")
            if words.first == "stop" { exit(0) }
            try emit(serve(words), to: directory.appendingPathComponent(String(file.dropLast(4)) + ".json").path)
        }
        Thread.sleep(forTimeInterval: 0.2)
    }
default:
    usage()
}
