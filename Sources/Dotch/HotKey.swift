import AppKit
import Carbon

/// Raccourci clavier global (API Carbon : aucune permission d'accessibilité requise).
final class HotKey {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var installed = false

    private var ref: EventHotKeyRef?
    private var id: UInt32 = 0
    private(set) var display = ""

    /// `spec` ressemble à "opt+space", "ctrl+opt+n", "cmd+shift+k".
    init?(_ spec: String, handler: @escaping () -> Void) {
        guard let (code, mods) = HotKey.parse(spec) else { return nil }
        HotKey.installIfNeeded()
        let id = HotKey.nextID
        HotKey.nextID += 1
        let hotKeyID = EventHotKeyID(signature: OSType(0x444F_5421), id: id) // "DOT!"
        let status = RegisterEventHotKey(code, mods, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr else { return nil }
        HotKey.handlers[id] = handler
        self.id = id
        display = HotKey.pretty(spec)
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        HotKey.handlers[id] = nil
    }

    private static func installIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hk
            )
            let id = hk.id
            DispatchQueue.main.async { HotKey.handlers[id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }

    private static func parts(_ spec: String) -> [String] {
        spec.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    static func parse(_ spec: String) -> (UInt32, UInt32)? {
        var mods: UInt32 = 0
        var key: UInt32?
        for p in parts(spec) {
            switch p {
            case "cmd", "command": mods |= UInt32(cmdKey)
            case "opt", "option", "alt": mods |= UInt32(optionKey)
            case "ctrl", "control": mods |= UInt32(controlKey)
            case "shift": mods |= UInt32(shiftKey)
            default: key = keyCodes[p]
            }
        }
        guard let key else { return nil }
        return (key, mods)
    }

    static func pretty(_ spec: String) -> String { displayParts(spec).joined() }

    /// Les touches une par une (["⌃", "⌥", "A"]) : pour les dessiner comme des touches de clavier.
    static func displayParts(_ spec: String) -> [String] {
        let p = parts(spec)
        var out: [String] = []
        if p.contains(where: { $0 == "ctrl" || $0 == "control" }) { out.append("⌃") }
        if p.contains(where: { ["opt", "option", "alt"].contains($0) }) { out.append("⌥") }
        if p.contains("shift") { out.append("⇧") }
        if p.contains(where: { $0 == "cmd" || $0 == "command" }) { out.append("⌘") }
        if let k = p.first(where: { keyCodes[$0] != nil }) {
            switch k {
            case "space": out.append(L("Espace"))
            case "return": out.append("↩")
            default: out.append(layoutCharacter(for: keyCodes[k]!) ?? k.uppercased())
            }
        }
        return out
    }

    /// Le caractère réellement gravé sur la touche, selon la disposition du clavier
    /// (AZERTY, QWERTZ…). Les raccourcis sont stockés par position physique de touche.
    static func layoutCharacter(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = data.withUnsafeBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return OSStatus(paramErr) }
            return UCKeyTranslate(
                base.assumingMemoryBound(to: UCKeyboardLayout.self),
                UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars
            )
        }
        guard status == noErr, length > 0 else { return nil }
        let s = String(utf16CodeUnits: chars, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s.uppercased()
    }

    static func name(for keyCode: UInt16) -> String? {
        keyCodes.first { $0.value == UInt32(keyCode) }?.key
    }

    static let keyCodes: [String: UInt32] = [
        "space": 49, "return": 36,
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29,
        "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
        ".": 47, ",": 43, "/": 44, ";": 41, "'": 39,
        "[": 33, "]": 30, "-": 27, "=": 24, "\\": 42, "`": 50,
    ]
}
