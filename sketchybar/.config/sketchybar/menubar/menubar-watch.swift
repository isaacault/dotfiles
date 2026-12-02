// SPDX-License-Identifier: MIT
// menubar-watch: tells sketchybar when the auto-hidden macOS menu bar slides
// in and out on the main display, so the bar can get out of its way (see
// menubar.lua). macOS posts no notification for this, so the window list is
// polled: the menu bar is a Window Server window that sits off-screen while
// hidden and joins the on-screen list the moment it starts to slide down.
// Needs no permissions (window owner, layer and bounds are public).
// Built by scripts/build-swift-tools.sh; started by menubar.lua.
import CoreGraphics
import Foundation

let menuBarLayer = Int(CGWindowLevelForKey(.mainMenuWindow))

func menuBarShown() -> Bool {
  let main = CGDisplayBounds(CGMainDisplayID())
  guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID)
    as? [[String: Any]] else { return false }
  return windows.contains { window in
    guard window[kCGWindowLayer as String] as? Int == menuBarLayer,
      window[kCGWindowOwnerName as String] as? String == "Window Server",
      let bounds = window[kCGWindowBounds as String] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary)
    else { return false }
    return frame.intersects(main)  // other displays have their own menu bar
  }
}

// The pointer pushing against the top edge is what reveals the menu bar.
func pointerAtTopEdge() -> Bool {
  guard let pointer = CGEvent(source: nil)?.location else { return true }
  let main = CGDisplayBounds(CGMainDisplayID())
  return pointer.x >= main.minX && pointer.x < main.maxX
    && pointer.y >= main.minY && pointer.y < main.minY + 8
}

func report(_ shown: Bool) {
  let trigger = Process()
  trigger.executableURL = URL(fileURLWithPath: "/usr/bin/env")
  trigger.arguments = ["sketchybar", "--trigger", "menubar_visibility", "VISIBLE=\(shown ? "on" : "off")"]
  do { try trigger.run() } catch { exit(1) }
  trigger.waitUntilExit()
  if trigger.terminationStatus != 0 { exit(1) }  // sketchybar is gone; so are we
}

var shown = false
var idleTicks = 0
while true {
  // Scan the window list only when it can matter: while the menu bar is down,
  // while the pointer is at the top edge, and once a second for reveals that
  // involve no pointer (ctrl-F2, Mission Control).
  let active = shown || pointerAtTopEdge()
  idleTicks = active ? 0 : idleTicks + 1
  if active || idleTicks % 20 == 0 {
    let now = menuBarShown()
    if now != shown {
      shown = now
      report(shown)
    }
  }
  usleep(active ? 25_000 : 50_000)
}
