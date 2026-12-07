import ApplicationServices
import CoreGraphics
import Darwin
import Foundation

public enum AccessibilityAPI {
    private typealias GetWindowIDFunc = @convention(c) (
        AXUIElement,
        UnsafeMutablePointer<CGWindowID>
    ) -> AXError

    private static let getWindowIDSymbol: GetWindowIDFunc? = {
        // RTLD_DEFAULT on Darwin is (void *)-2
        guard let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2),
              let sym = dlsym(rtldDefault, "_AXUIElementGetWindow")
        else {
            return nil
        }
        return unsafeBitCast(sym, to: GetWindowIDFunc.self)
    }()

    public static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    public static func windowID(for element: AXUIElement) -> UInt32? {
        guard let fn = getWindowIDSymbol else { return nil }
        var wid: CGWindowID = 0
        guard fn(element, &wid) == .success, wid != 0 else { return nil }
        return wid
    }

    public static func copyBool(_ element: AXUIElement, attribute: String) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let number = value as? NSNumber
        else {
            return nil
        }
        return number.boolValue
    }

    public static func copyString(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let str = value as? String
        else {
            return nil
        }
        return str
    }

    public static func copyWindows(forPID pid: Int32) -> [AXUIElement] {
        let appElement = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement]
        else {
            return []
        }
        return elements
    }

    public static func copyFrame(of window: AXUIElement) -> Rect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?

        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posVal = posRef,
              let sizeVal = sizeRef
        else {
            return nil
        }

        var origin = CGPoint.zero
        var size = CGSize.zero

        guard AXValueGetValue(posVal as! AXValue, .cgPoint, &origin),
              AXValueGetValue(sizeVal as! AXValue, .cgSize, &size)
        else {
            return nil
        }

        return Rect(origin: Point(origin), size: Size(size))
    }

    @discardableResult
    public static func setOrigin(_ origin: Point, of window: AXUIElement) -> Bool {
        var pt = origin.cgPoint
        guard let value = AXValueCreate(.cgPoint, &pt) else { return false }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    }

    @discardableResult
    public static func setSize(_ size: Size, of window: AXUIElement) -> Bool {
        var sz = size.cgSize
        guard let value = AXValueCreate(.cgSize, &sz) else { return false }
        return AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) == .success
    }

    @discardableResult
    public static func setBool(_ bool: Bool, attribute: String, on element: AXUIElement) -> Bool {
        let cfBool: CFBoolean = bool ? kCFBooleanTrue : kCFBooleanFalse
        return AXUIElementSetAttributeValue(element, attribute as CFString, cfBool) == .success
    }

    @discardableResult
    public static func performAction(_ action: String, on element: AXUIElement) -> Bool {
        AXUIElementPerformAction(element, action as CFString) == .success
    }

    public static func focusedApplicationPID() -> Int32? {
        let systemWide = AXUIElementCreateSystemWide()
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &value) == .success,
              let appRef = value
        else {
            return nil
        }
        var pid: pid_t = 0
        guard AXUIElementGetPid(appRef as! AXUIElement, &pid) == .success, pid > 0 else {
            return nil
        }
        return pid
    }
}
