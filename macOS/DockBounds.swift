import AppKit
import ApplicationServices

// WindowServer and accessibility coordinates are screen points measured from the
// upper left of the display with the menu bar. No screen pixels are requested.
struct DockSpan: Encodable, Equatable {
    let left: Double
    let right: Double
    let screen_width: Double
    let source: String

    init(rect: CGRect, screen: CGRect, source: String) {
        left = max(0, rect.minX - screen.minX)
        right = min(screen.width, rect.maxX - screen.minX)
        screen_width = screen.width
        self.source = source
    }
}

func isBottomBar(_ frame: CGRect, on screen: CGRect) -> Bool {
    frame.width >= 32 && frame.width <= screen.width + 1 &&
    frame.height >= 8 && frame.height <= min(220, screen.height * 0.4) &&
    frame.maxY >= screen.maxY - 22 && frame.maxY <= screen.maxY + 2 &&
    frame.minX >= screen.minX - 1 && frame.maxX <= screen.maxX + 1
}

func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

func frame(of element: AXUIElement) -> CGRect? {
    guard let position = attribute(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
          let size = attribute(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
    var point = CGPoint.zero
    var extent = CGSize.zero
    guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
          AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
    return CGRect(origin: point, size: extent)
}

func accessibleDock(pid: pid_t, screen: CGRect, minimized: inout Int) -> DockSpan? {
    // AXIsProcessTrusted() never displays an authorization prompt.
    guard AXIsProcessTrusted() else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    let groups = attribute(app, kAXChildrenAttribute) as? [AXUIElement] ?? []
    for list in groups where attribute(list, kAXRoleAttribute) as? String == kAXListRole {
        if let rect = frame(of: list), isBottomBar(rect, on: screen), rect.width > rect.height {
            return DockSpan(rect: rect, screen: screen, source: "ax-list")
        }
        let children = attribute(list, kAXChildrenAttribute) as? [AXUIElement] ?? []
        var union = CGRect.null
        for tile in children {
            if attribute(tile, kAXSubroleAttribute) as? String == kAXMinimizedWindowDockItemSubrole {
                minimized += 1
            }
            guard let rect = frame(of: tile), !rect.isEmpty, screen.contains(rect.midpoint),
                  rect.maxY >= screen.maxY - 28 else { continue }
            union = union.union(rect)
        }
        if !union.isNull, union.width > union.height, isBottomBar(union, on: screen) {
            // The union ends on the outer tiles. Include a small bezel at both ends.
            return DockSpan(rect: union.insetBy(dx: -4, dy: 0), screen: screen, source: "ax-tiles")
        }
    }
    return nil
}

extension CGRect {
    var midpoint: CGPoint { CGPoint(x: midX, y: midY) }
}

func windowDock(pid: pid_t, screen: CGRect) -> DockSpan? {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    let dockLayer = Int(CGWindowLevelForKey(.dockWindow))
    let frames = windows.compactMap { window -> CGRect? in
        guard window[kCGWindowOwnerPID as String] as? Int32 == pid,
              window[kCGWindowLayer as String] as? Int == dockLayer,
              let bounds = window[kCGWindowBounds as String] as? [String: Any],
              let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
              isBottomBar(rect, on: screen), rect.width > rect.height * 1.5,
              rect.width < screen.width - 2 else { return nil }
        return rect
    }
    guard let best = frames.max(by: { $0.width < $1.width }) else { return nil }
    return DockSpan(rect: best, screen: screen, source: "cg-window")
}

func appIDs(in tiles: [[String: Any]]) -> Set<String> {
    Set(tiles.compactMap { tile in
        let data = tile["tile-data"] as? [String: Any]
        return data?["bundle-identifier"] as? String
    })
}

func estimate(screen: CGRect, bottomInset: CGFloat, minimized: Int, running: [NSRunningApplication]) -> DockSpan {
    let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.dock") ?? [:]
    let pinned = prefs["persistent-apps"] as? [[String: Any]] ?? []
    let others = prefs["persistent-others"] as? [[String: Any]] ?? []
    let recents = prefs["recent-apps"] as? [[String: Any]] ?? []
    let staticOnly = prefs["static-only"] as? Bool ?? false
    let showRecent = prefs["show-recents"] as? Bool ?? true
    let pinnedIDs = appIDs(in: pinned).union(["com.apple.finder"])
    let activeIDs = Set(running.filter { !$0.isTerminated && $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier))
    let transientIDs = activeIDs.union(showRecent ? appIDs(in: recents) : []).subtracting(pinnedIDs)
    let fixedApps = staticOnly ? 0 : pinned.count
    let transient = staticOnly ? activeIDs.subtracting(["com.apple.finder"]).count : transientIDs.count
    let looseWindows = (prefs["minimize-to-application"] as? Bool ?? false) ? 0 : minimized
    let count = 2 + fixedApps + transient + (staticOnly ? 0 : others.count) + looseWindows // Finder and Trash
    let separators = transient > 0 && showRecent && !staticOnly ? 2 : 1
    let preference = CGFloat(prefs["tilesize"] as? Double ?? 48)
    let tile = min(max(preference, 16), bottomInset >= 24 ? max(16, bottomInset - 12) : 128)
    let pitch = tile + max(2.5, tile * 0.08)
    let width = min(screen.width, ceil(CGFloat(count) * pitch + CGFloat(separators) * 5 + tile * 0.65))
    let x: CGFloat
    switch prefs["pinning"] as? String {
    case "start": x = screen.minX
    case "end": x = screen.maxX - width
    default: x = screen.midX - width / 2
    }
    return DockSpan(rect: CGRect(x: x, y: 0, width: width, height: tile), screen: screen, source: "estimated")
}

@MainActor
func measure() -> DockSpan {
    let display = CGMainDisplayID()
    let screen = CGDisplayBounds(display)
    let primary = NSScreen.screens.first { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32) == display }
    let bottomInset = primary.map { $0.visibleFrame.minY - $0.frame.minY } ?? 0
    let running = NSWorkspace.shared.runningApplications
    let dock = running.first { $0.bundleIdentifier == "com.apple.dock" }
    var minimized = 0
    return dock.flatMap { app in
        accessibleDock(pid: app.processIdentifier, screen: screen, minimized: &minimized)
            ?? windowDock(pid: app.processIdentifier, screen: screen)
    } ?? estimate(screen: screen, bottomInset: bottomInset, minimized: minimized, running: running)
}

func emit(_ span: DockSpan) {
    guard var json = try? JSONEncoder().encode(span) else { return }
    json.append(0x0a)
    // FileHandle writes directly to the descriptor, including when stdout is a pipe.
    do { try FileHandle.standardOutput.write(contentsOf: json) } catch { exit(0) }
}

@MainActor
func run() {
    let arguments = CommandLine.arguments
    if arguments.count == 1 {
        emit(measure())
    } else if arguments.count == 3, arguments[1] == "--watch", let parent = pid_t(arguments[2]), parent > 1 {
        let originalParent = getppid()
        var previous: DockSpan?
        while getppid() == originalParent && (kill(parent, 0) == 0 || errno == EPERM) {
            autoreleasepool {
                let span = measure()
                if previous != span {
                    emit(span)
                    previous = span
                }
            }
            // NSWorkspace refreshes its running applications between run-loop turns.
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 2))
        }
    } else {
        exit(2)
    }
}

MainActor.assumeIsolated { run() }
