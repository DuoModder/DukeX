import Darwin
import Foundation

final class SteamControllerSession {
    static let shared = SteamControllerSession()

    private let center: SteamControllerCenter
    private let bridge: SteamControllerCoreBridge
    private var hasStarted = false
    private var connectedControllerIDs = Set<UUID>()
    private(set) var isConnected = false

    private init() {
        center = SteamControllerCenter()
        bridge = SteamControllerCoreBridge()
    }

    func start() {
        guard !hasStarted else {
            return
        }
        hasStarted = true
        center.publishExtendedGamepad = false
        center.addBridge(bridge)
        center.onControllersChange = { [weak self] controllers in
            guard let self else {
                return
            }

            self.bridge.setControllers(controllers)
            let controllerIDs = Set(controllers.map(\.id))
            guard controllerIDs != self.connectedControllerIDs else {
                return
            }
            self.connectedControllerIDs = controllerIDs
            self.isConnected = !controllers.isEmpty
            NotificationCenter.default.post(
                name: .dukeXSteamControllerConnectionChanged,
                object: self
            )
        }
        center.start()
    }
}

private final class SteamControllerCoreBridge: SteamGamepadBridge {
    private typealias SetSteamControllerState = @convention(c) (
        CInt,
        UInt32,
        Int16,
        Int16,
        Int16,
        Int16,
        Int16,
        Int16
    ) -> Void

    private var coreHandle: UnsafeMutableRawPointer?
    private var setSteamControllerState: SetSteamControllerState?
    private var didLogMissingCoreSymbol = false
    private var isConnected = false
    private var hasSlotZero = false
    private var buttons: UInt32 = 0
    private var leftTrigger: Int16 = 0
    private var rightTrigger: Int16 = 0
    private var leftX: Int16 = 0
    private var leftY: Int16 = 0
    private var rightX: Int16 = 0
    private var rightY: Int16 = 0

    func setControllers(_ controllers: [SteamController]) {
        isConnected = !controllers.isEmpty
        hasSlotZero = controllers.contains { $0.sdlSlot == 0 }
        if !hasSlotZero {
            resetInput()
        }
        publishState()
    }

    func setButton(_ button: SteamGamepadButton, pressed: Bool, slot: Int) {
        guard slot == 0 else {
            return
        }
        if button == .guide {
            if pressed {
                NotificationCenter.default.post(name: .dukeXSteamMenuRequested, object: nil)
            }
            return
        }
        guard let mask = Self.buttonMask(for: button) else {
            return
        }
        if pressed {
            buttons |= mask
        } else {
            buttons &= ~mask
        }
        publishState()
    }

    func setLeftStick(x: Float, y: Float, slot: Int) {
        guard slot == 0 else {
            return
        }
        leftX = Self.axisValue(x)
        leftY = Self.axisValue(y)
        publishState()
    }

    func setRightStick(x: Float, y: Float, slot: Int) {
        guard slot == 0 else {
            return
        }
        rightX = Self.axisValue(x)
        rightY = Self.axisValue(y)
        publishState()
    }

    func setTriggers(left: Float, right: Float, slot: Int) {
        guard slot == 0 else {
            return
        }
        leftTrigger = Self.triggerValue(left)
        rightTrigger = Self.triggerValue(right)
        publishState()
    }

    private func publishState() {
        guard let setter = resolveSetSteamControllerState() else {
            return
        }
        let connected = isConnected
        setter(
            connected ? 1 : 0,
            connected ? buttons : 0,
            connected ? leftTrigger : 0,
            connected ? rightTrigger : 0,
            connected ? leftX : 0,
            connected ? leftY : 0,
            connected ? rightX : 0,
            connected ? rightY : 0
        )
    }

    private func resetInput() {
        buttons = 0
        leftTrigger = 0
        rightTrigger = 0
        leftX = 0
        leftY = 0
        rightX = 0
        rightY = 0
    }

    private func resolveSetSteamControllerState() -> SetSteamControllerState? {
        if let setSteamControllerState {
            return setSteamControllerState
        }
        guard let frameworksURL = Bundle.main.privateFrameworksURL else {
            logMissingCoreSymbol("missing private frameworks URL")
            return nil
        }
        let coreURL = frameworksURL.appendingPathComponent("libxemu-ios-core.dylib")
        guard let handle = dlopen(coreURL.path, RTLD_NOW | RTLD_LOCAL) else {
            let errorMessage = dlerror().map { String(cString: $0) } ?? "dlopen failed"
            logMissingCoreSymbol(errorMessage)
            return nil
        }
        guard let symbol = dlsym(handle, "xemu_ios_set_steam_controller_state") else {
            logMissingCoreSymbol("xemu_ios_set_steam_controller_state is unavailable")
            return nil
        }

        coreHandle = handle
        let setter = unsafeBitCast(symbol, to: SetSteamControllerState.self)
        setSteamControllerState = setter
        NSLog("Steam controller core input bridge resolved")
        return setter
    }

    private func logMissingCoreSymbol(_ message: String) {
        guard !didLogMissingCoreSymbol else {
            return
        }
        didLogMissingCoreSymbol = true
        NSLog("Steam controller core input bridge unavailable: %@", message)
    }

    private static func buttonMask(for button: SteamGamepadButton) -> UInt32? {
        switch button {
        case .south: return 1 << 0
        case .east: return 1 << 1
        case .west: return 1 << 2
        case .north: return 1 << 3
        case .dpadLeft: return 1 << 4
        case .dpadUp: return 1 << 5
        case .dpadRight: return 1 << 6
        case .dpadDown: return 1 << 7
        case .view: return 1 << 8
        case .menu: return 1 << 9
        case .leftBumper: return 1 << 10
        case .rightBumper: return 1 << 11
        case .leftStick: return 1 << 12
        case .rightStick: return 1 << 13
        case .guide, .quickAccess: return nil
        }
    }

    private static func axisValue(_ value: Float) -> Int16 {
        let clamped = max(-1, min(1, value))
        let scaled = clamped >= 0 ? clamped * 32767 : clamped * 32768
        return Int16(max(-32768, min(32767, Int(scaled.rounded()))))
    }

    private static func triggerValue(_ value: Float) -> Int16 {
        let clamped = max(0, min(1, value))
        return Int16((clamped * 32767).rounded())
    }
}
