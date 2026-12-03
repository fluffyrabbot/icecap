# Observations of the macOS 26 menu bar

icecap is a clean-room implementation. Its design rests on Apple's public documentation
and on the observations below, made on 2026-11-23 on macOS 26.7.2 (25G320), on a
MacBook Pro with a notch and two external displays. Nobody working on icecap read the
source of Ice, Thaw, IceMelt, Bartender or any other menu bar manager. Small probe
programs, written for the purpose and not kept, made each observation. The window list
came from `CGWindowListCopyWindowInfo`, the icons from the Accessibility API, and
pictures from `screencapture`.

## Status item windows

- The window server lists every status item as a window on layer 25 owned by Control
  Center, not by the application that created the item. The window's name is often the
  owner's bundle identifier, but it varies per display (`Item-0`, `Clock`, the autosave
  name, a process identifier).
- Each display's menu bar has its own copy of every status item window.
- Icons that do not fit, such as those behind the notch, keep their windows but are
  marked as not on screen.
- A status item's window is capped at about 5,000 points wide; a requested length of
  6,000 or 10,000 gave a 5,016-point window.
- A status item whose window extends past the edge of the display is not drawn at all.
  A chevron drawn at the right end of a wide status item did not appear, while the same
  item at 24 points showed it.
- ScreenCaptureKit captured status item windows that were on screen. Windows pushed off
  the display captured as fully transparent images.

## Placement

- A status item's place is governed by `NSStatusItem Preferred Position <autosave name>`
  in the owning application's defaults. The system orders the icons by these values,
  the smallest at the right. The values approximately equal the distance in points from
  the icon's right edge to the display's right edge.
- An item that is already wide when added lands at the far left. One added narrow and
  widened later keeps its place.
- A wide item pushes every icon to its left beyond the display's left edge. Icons to its
  right, and the front application's own menus, are unaffected: hit tests at the
  application's menu titles still found its menu bar items.
- Dragging an icon with ⌘ rewrites the preferred positions of several items, not only
  the dragged one, and records the new value in the owner's defaults. Status item
  windows post no `NSWindow.didMoveNotification` when this happens.
- Within a process that has seen a drag, a status item added again (even under a new
  autosave name) was not reliably placed at its recorded preferred position. A new
  process placed the same item correctly.

## Accessibility

- Each application's `AXExtrasMenuBar` attribute lists its status items, with position,
  size, description and the `AXPress` action. Positions are reported for the display
  whose menu bar is active.
- `AXPress` opens an icon's menu even while the icon is pushed off the display, but the
  menu then appears off the display too. Some owners open the menu and still return
  `kAXErrorCannotComplete`.
- An icon's position, read through an element kept from an earlier query, can stay stale
  after the window server has moved the icon.

## Menus

- A status item's menu is a window on layer 101 owned by the item's application, its
  top edge a few points below the icon.
- An open menu's window can be missing from one listing of on-screen windows while the
  menu stays open.

## Status items of separate processes

Observed on 2026-11-26 on macOS 26.7.4 (25G422), on the same Mac, with two copies of one
probe program under different names, so that each had its own defaults domain. Each
copy wrote a preferred position for its autosave name, then added one status item with
a short title; a signal set the item's length to 5,000 points or back to its title.

- The system orders status items of different processes by their preferred positions,
  each read from its own process's defaults. An item added by a second process at a
  position 0.5 larger than the first process's item landed immediately left of it, with
  no icon between.
- Widened to 5,000 points, the second process's item pushed every icon to its left off
  the display, while the first process's item stayed in place on it.
- Ending the second process restored the icons; starting it again placed its item beside
  the first one again. Three restarts in a row each placed it correctly.
- After the first process's item was dragged with ⌘ to a new place, past other icons,
  that process recorded the new position (615, then 517 after dragging it back). A new
  second process started at that position plus 0.5 landed immediately left of the
  dragged item both times, and hid exactly the icons to its left once widened. The first
  process never added its item again.

## Allow in the Menu Bar

Observed on 2026-12-02 on macOS 26.7.4 (25G424), on the same Mac, with a probe program
whose one status item logged its `isVisible`, its key-value observations of `isVisible`
and its own window's frame every second, and with icecap running, while each was turned
off and on again under Allow in the Menu Bar in the Menu Bar settings.

- The list names an application started from a shell after the process that started it;
  started through Launch Services, the probe had a row of its own, named by its bundle
  identifier. icecap and its helper share one row, `icecap`.
- Turning an application off neither cleared `isVisible` nor sent a key-value
  observation of it, in either direction. The item's own window stayed visible.
- Control Center removed every status window of the turned-off application, on every
  display. The item's own window was left 22 points tall at the top of a display, where
  menu bars are 30 points tall on the external displays and 33 on the built-in one. An
  item that had been pushed off the display was parked with its right edge on that
  display's left edge; an item on the display kept its place.
- The Accessibility API still listed the parked item, with the same role, subrole,
  actions and enabled state as a drawn one. Its frame was centered 11 points below the
  display's top, while the icons of the menu bar, 22, 24 or 26 points tall, all shared a
  center half the menu bar's height below it.
- The parked item stayed where it was parked when the active menu bar moved to another
  display.
- Turning icecap off parked both the chevron and the spacer: the hidden icons returned to
  the menu bar. Turned on again, both were drawn in their places and the spacer hid the
  group again.
- An item pushed off the display while turned on kept a Control Center window, marked as
  not on screen, with exactly the frame of the item's own window.

## Withdrawing and granting Accessibility

Observed on 2026-12-03 on macOS 26.7.4 (25G424), on the same Mac, with icecap running and
checking every two seconds, while its switch under Privacy & Security › Accessibility was
turned off and on again.

- Turning the switch off asked for Touch ID or the password; turning it on again a few
  seconds later did not.
- `AXIsProcessTrusted` answered false at the first check after the switch was turned off,
  and true at the first check after it was turned on again, in the same process.
