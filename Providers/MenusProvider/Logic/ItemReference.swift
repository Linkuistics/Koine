import CryptoKit
import Foundation

/// The item reference and its check digits (docs/specs/app-menus.md, "Item references" and "Why a reference carries
/// check digits"). An item reference is `koine://menus/item/<pid>/<start>/<session>/<token>/<check>`:
///
/// - `<pid>` and `<start>` name the process incarnation.
/// - `<session>` names the run of the provider that holds the element, as 16 hexadecimal digits.
/// - `<token>` names the held element in that run, as a decimal number from 1.
/// - `<check>` is the first 16 hexadecimal digits of an HMAC-SHA256 under the secret key of the run.
///
/// A held element follows its place, not its item. So the check digits bind each reference to the item and to every
/// title and shortcut of its menu, as the read saw them. The key makes them a proof that a read of this run issued
/// them, so a client that builds or edits a reference cannot compute check digits that pass.
struct ItemReference: Equatable, Hashable, Sendable {
    static let prefix = "koine://menus/item/"

    let process: ProcessIncarnation
    let session: UInt64
    let token: UInt64
    let check: UInt64

    var uri: String {
        "\(Self.prefix)\(process.pid)/\(process.startMicroseconds)/\(Self.hex(session))/\(token)/\(Self.hex(check))"
    }

    /// Nil unless `uri` is exactly a text that `uri` produces.
    init?(_ uri: String) {
        guard uri.hasPrefix(Self.prefix) else { return nil }
        let parts = uri.dropFirst(Self.prefix.count).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 5, let process = ProcessIncarnation(pid: parts[0], start: parts[1]),
            parts[2].count == 16, let session = UInt64(parts[2], radix: 16),
            let token = UInt64(parts[3]), token > 0,
            parts[4].count == 16, let check = UInt64(parts[4], radix: 16)
        else { return nil }
        self.init(process: process, session: session, token: token, check: check)
        // Lowercase digits, no signs and no leading zeros in the token: one item has one reference.
        guard self.uri == uri else { return nil }
    }

    init(process: ProcessIncarnation, session: UInt64, token: UInt64, check: UInt64) {
        self.process = process
        self.session = session
        self.token = token
        self.check = check
    }

    static func hex(_ value: UInt64) -> String {
        let digits = String(value, radix: 16)
        return String(repeating: "0", count: 16 - digits.count) + digits
    }
}

/// The check digits of an item reference.
enum CheckDigits {
    /// The first 64 bits of the HMAC-SHA256 under `key`. The message covers the process incarnation, the session and
    /// the token, the title and the raw shortcut of the item, and the title and the raw shortcut of every item of the
    /// menu that lists it, in order. A shortcut counts as its character, its key code, its glyph and its raw mask.
    /// Each value carries its length or its presence, so two different sets of values never give one message.
    static func of(
        key: SymmetricKey, process: ProcessIncarnation, session: UInt64, token: UInt64, item: CheckedItem,
        menu: [CheckedItem]
    ) -> UInt64 {
        var message = Message()
        message.append("koine-menus-item-check-1")
        message.append(Int64(process.pid))
        message.append(process.startMicroseconds)
        message.append(session)
        message.append(token)
        message.append(item)
        message.append(UInt64(menu.count))
        for sibling in menu { message.append(sibling) }
        let code = HMAC<SHA256>.authenticationCode(for: message.bytes, using: key)
        return Data(code).prefix(8).reduce(0) { $0 << 8 | UInt64($1) }
    }

    /// An unambiguous byte form of the values that the check covers.
    private struct Message {
        var bytes: [UInt8] = []

        mutating func append(_ value: UInt64) {
            bytes += (0..<8).reversed().map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
        }

        mutating func append(_ value: Int64) { append(UInt64(bitPattern: value)) }

        mutating func append(_ text: String) {
            let utf8 = Array(text.utf8)
            append(UInt64(utf8.count))
            bytes += utf8
        }

        mutating func append(optional text: String?) {
            guard let text else { bytes.append(0); return }
            bytes.append(1)
            append(text)
        }

        mutating func append(optional value: Int?) {
            guard let value else { bytes.append(0); return }
            bytes.append(1)
            append(Int64(value))
        }

        mutating func append(_ item: CheckedItem) {
            append(item.title)
            append(optional: item.shortcut.character)
            append(optional: item.shortcut.keyCode)
            append(optional: item.shortcut.glyph)
            append(optional: item.shortcut.mask)
        }
    }
}
