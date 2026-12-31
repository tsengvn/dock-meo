import Carbon
import Foundation

public final class HotKeyManager: @unchecked Sendable {
    public enum Action: UInt32, Sendable {
        case toggleDebugOverlay = 1
        case togglePauseHide = 2
    }

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private let onAction: @Sendable (Action) -> Void
    private let signature: OSType = 0x444D_454F // "DMEO"

    public init(onAction: @escaping @Sendable (Action) -> Void) {
        self.onAction = onAction
    }

    public func register() {
        guard eventHandlerRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, rawUserData -> OSStatus in
                guard let event, let rawUserData else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<HotKeyManager>.fromOpaque(rawUserData).takeUnretainedValue()
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr, hotKeyID.signature == manager.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                if let action = Action(rawValue: hotKeyID.id) {
                    manager.onAction(action)
                    return noErr
                }
                return OSStatus(eventNotHandledErr)
            },
            1,
            &eventSpec,
            userData,
            &eventHandlerRef
        )
        guard status == noErr else { return }

        let modifiers = UInt32(cmdKey | shiftKey)
        registerSingle(keyCode: UInt32(kVK_ANSI_D), modifiers: modifiers, action: .toggleDebugOverlay)
        registerSingle(keyCode: UInt32(kVK_ANSI_P), modifiers: modifiers, action: .togglePauseHide)
    }

    private func registerSingle(keyCode: UInt32, modifiers: UInt32, action: Action) {
        let hotKeyID = EventHotKeyID(signature: signature, id: action.rawValue)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr, let ref {
            hotKeyRefs.append(ref)
        }
    }

    public func unregister() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    deinit {
        unregister()
    }
}
