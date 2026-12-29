import Carbon
import Foundation

/// Uses a registered hot key, without installing a keyboard event tap.
final class GlobalShortcut {
    enum Choice: Int, CaseIterable {
        case standard = 0, controlShift, shiftCommand, disabled
        var label: String {
            switch self {
            case .standard: return "⌃⌥空格"
            case .controlShift: return "⌃⇧空格"
            case .shiftCommand: return "⇧⌘空格"
            case .disabled: return "关闭"
            }
        }
        var flags: UInt32 {
            switch self {
            case .standard: return UInt32(controlKey | optionKey)
            case .controlShift: return UInt32(controlKey | shiftKey)
            case .shiftCommand: return UInt32(shiftKey | cmdKey)
            case .disabled: return 0
            }
        }
    }
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private(set) var current = Choice.disabled
    var callback: (() -> Void)?
    var unavailable = false
    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let err = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                        nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard err == noErr, key.signature == 0x58435431 else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { shortcut.callback?() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        unavailable = !choose(Choice(rawValue: UserDefaults.standard.integer(forKey: "activationShortcut")) ?? .standard)
    }

    func choose(_ choice: Choice) -> Bool {
        var newRef: EventHotKeyRef?
        if choice != .disabled && current != choice {
            let key = EventHotKeyID(signature: 0x58435431, id: UInt32(choice.rawValue + 1))
            let status = RegisterEventHotKey(UInt32(kVK_Space), choice.flags, key, GetApplicationEventTarget(), 0, &newRef)
            if status != noErr { return false }
        }
        if choice != current {
            if let ref { UnregisterEventHotKey(ref) }
            ref = newRef
        }
        unavailable = false
        current = choice
        UserDefaults.standard.set(choice.rawValue, forKey: "activationShortcut")
        return true
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
