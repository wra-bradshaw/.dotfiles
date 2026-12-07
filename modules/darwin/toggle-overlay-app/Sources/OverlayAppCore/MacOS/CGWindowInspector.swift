import CoreGraphics
import Foundation

public enum CGWindowInspector {
    public static func activeDisplays() -> [DisplayInfo] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else {
            let mainID = CGMainDisplayID()
            return [DisplayInfo(id: mainID, bounds: Rect(CGDisplayBounds(mainID)), isMain: true)]
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displayIDs, &count) == .success else {
            let mainID = CGMainDisplayID()
            return [DisplayInfo(id: mainID, bounds: Rect(CGDisplayBounds(mainID)), isMain: true)]
        }

        let mainID = CGMainDisplayID()
        return displayIDs.prefix(Int(count)).map { id in
            DisplayInfo(
                id: id,
                bounds: Rect(CGDisplayBounds(id)),
                isMain: id == mainID
            )
        }
    }

    public static func onScreenWindows() -> [OnScreenWindowInfo] {
        guard let rawList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        var result: [OnScreenWindowInfo] = []
        result.reserveCapacity(rawList.count)

        for entry in rawList {
            guard let pidNum = entry[kCGWindowOwnerPID as String] as? NSNumber,
                  let layerNum = entry[kCGWindowLayer as String] as? NSNumber,
                  let widNum = entry[kCGWindowNumber as String] as? NSNumber,
                  let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary
            else {
                continue
            }

            var cgRect = CGRect.zero
            guard CGRectMakeWithDictionaryRepresentation(boundsDict, &cgRect) else {
                continue
            }

            let alpha = (entry[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1.0

            result.append(
                OnScreenWindowInfo(
                    windowID: widNum.uint32Value,
                    ownerPID: pidNum.int32Value,
                    layer: layerNum.intValue,
                    bounds: Rect(cgRect),
                    alpha: alpha
                )
            )
        }

        return result
    }

    public static func cursorLocation() -> Point? {
        guard let event = CGEvent(source: nil) else { return nil }
        return Point(event.location)
    }
}
