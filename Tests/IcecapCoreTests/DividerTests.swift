import CoreGraphics
import IcecapCore
import Testing

/// Frames below were measured on a 1512-point built-in display under macOS 26.7
/// (see docs/OBSERVATIONS.md); the divider belongs to process 1.
private func item(_ processIdentifier: Int32, _ bundle: String?, x: CGFloat, width: CGFloat = 38, index: Int = 0) -> MenuBarItem {
    MenuBarItem(
        processIdentifier: processIdentifier,
        bundleIdentifier: bundle,
        applicationName: bundle ?? "Unknown",
        accessibilityDescription: nil,
        index: index,
        frame: CGRect(x: x, y: 0, width: width, height: 33)
    )
}

@Suite struct DividerGroupTests {
    let others = [
        item(10, "com.google.Chrome", x: 714),
        item(11, "com.trongduong.snapzy", x: 785, width: 34),
        item(12, "io.tailscale.ipn.macsys", x: 935),
        item(13, "com.apple.systemuiserver", x: 1002),
        item(14, "com.apple.controlcenter", x: 1357, width: 157),
    ]

    @Test func groupHoldsTheIconsLeftOfTheDivider() {
        let divider = CGRect(x: 973, y: 0, width: 38, height: 33)
        let group = Divider.groupItems(others + [item(1, "icecap", x: 973)], dividerFrame: divider, excludingProcesses: [1])
        #expect(group.map(\.processIdentifier) == [10, 11, 12])
    }

    @Test func theSpacersIconIsLeftOutOfTheGroupWithIcecaps() {
        let divider = CGRect(x: 973, y: 0, width: 38, height: 33)
        let spacer = item(2, "com.memorysynchub.icecap.spacer", x: 973 - 5_000, width: 5_000)
        let group = Divider.groupItems(others + [spacer], dividerFrame: divider, excludingProcesses: [1, 2])
        #expect(group.map(\.processIdentifier) == [10, 11, 12])
    }

    @Test func iconsPushedOffTheDisplayStayInTheGroup() {
        let divider = CGRect(x: 973, y: 0, width: 38, height: 33)
        let pushedLeft = others.map { member -> MenuBarItem in
            var moved = member
            if member.frame.maxX <= 973 { moved.frame.origin.x -= 5_000 }
            return moved
        }
        let group = Divider.groupItems(pushedLeft, dividerFrame: divider, excludingProcesses: [1])
        #expect(group.map(\.processIdentifier) == [10, 11, 12])
    }

    @Test func iconsOnAnotherRowOrNotLaidOutAreNotInTheGroup() {
        let divider = CGRect(x: 973, y: 0, width: 38, height: 33)
        var otherDisplay = item(20, "com.example.other", x: 500)
        otherDisplay.frame.origin.y = -64
        var notLaidOut = item(21, "com.apple.controlcenter", x: 0)
        notLaidOut.frame.size = .zero
        let group = Divider.groupItems([otherDisplay, notLaidOut], dividerFrame: divider, excludingProcesses: [1])
        #expect(group.isEmpty)
    }

    /// Measured on a 1920-point display left of the built-in one, its top at -98, while
    /// Allow Probe was turned off under Allow in the Menu Bar.
    @Test func iconsOfAnApplicationTurnedOffInTheMenuBarAreNotInTheGroup() {
        let divider = CGRect(x: -493, y: -95, width: 29, height: 24)
        func icon(_ processIdentifier: Int32, _ frame: CGRect) -> MenuBarItem {
            MenuBarItem(
                processIdentifier: processIdentifier,
                bundleIdentifier: nil,
                applicationName: "Application \(processIdentifier)",
                accessibilityDescription: nil,
                index: 0,
                frame: frame
            )
        }
        let parked = icon(30, CGRect(x: -1996, y: -99, width: 77, height: 24))
        let shown = [
            icon(31, CGRect(x: -859, y: -95, width: 24, height: 24)),
            icon(32, CGRect(x: -535, y: -96, width: 42, height: 26)),
            icon(33, CGRect(x: -457 - 100, y: -94, width: 22, height: 22)),
        ]
        let group = Divider.groupItems([parked] + shown, dividerFrame: divider, excludingProcesses: [1])
        #expect(group.map(\.processIdentifier) == [31, 33, 32])
    }

    @Test func groupIsOrderedLeftToRight() {
        let divider = CGRect(x: 973, y: 0, width: 38, height: 33)
        let group = Divider.groupItems(others.reversed(), dividerFrame: divider, excludingProcesses: [1])
        #expect(group.map(\.frame.minX) == [714, 785, 935])
    }
}

@Suite struct InitialPositionTests {
    @Test func divisionLandsJustLeftOfTheLeftmostSystemIcon() {
        let items = [
            item(12, "io.tailscale.ipn.macsys", x: 935),
            item(13, "com.apple.systemuiserver", x: 1002),
            item(14, "com.apple.controlcenter", x: 1357, width: 157),
        ]
        let position = Divider.initialPreferredPosition(items: items, displayMaxX: 1512, fallback: 300)
        // 510 points separate the system icon's left edge from the display's right edge.
        #expect(position == 509)
    }

    @Test func withoutSystemIconsTheFallbackApplies() {
        let items = [item(12, "io.tailscale.ipn.macsys", x: 935)]
        #expect(Divider.initialPreferredPosition(items: items, displayMaxX: 1512, fallback: 300) == 300)
    }

    @Test func systemIconsThatAreNotLaidOutAreIgnored() {
        var hidden = item(14, "com.apple.controlcenter", x: 0)
        hidden.frame.size = .zero
        let items = [hidden, item(13, "com.apple.Spotlight", x: 1283, width: 32)]
        #expect(Divider.initialPreferredPosition(items: items, displayMaxX: 1512, fallback: 300) == 228)
    }
}

@Suite struct MenuBarItemTests {
    @Test func nameFallsBackToTheApplicationName() {
        var subject = item(10, "com.google.Chrome", x: 0)
        #expect(subject.name == "com.google.Chrome")
        subject.accessibilityDescription = ""
        #expect(subject.name == "com.google.Chrome")
        subject.accessibilityDescription = "Battery"
        #expect(subject.name == "Battery")
    }

    @Test func sharedNamesAreNumberedInOrder() {
        var described = item(12, "io.tailscale.ipn.macsys", x: 300)
        described.accessibilityDescription = "Tailscale"
        let items = [
            item(10, "com.google.Chrome", x: 0, index: 0),
            item(11, "com.trongduong.snapzy", x: 100),
            item(10, "com.google.Chrome", x: 200, index: 1),
            described,
        ]
        #expect(MenuBarItem.listedNames(of: items) == [
            "com.google.Chrome 1", "com.trongduong.snapzy", "com.google.Chrome 2", "Tailscale",
        ])
    }

    @Test func identityIgnoresPosition() {
        let before = item(10, "com.google.Chrome", x: -2000, index: 1)
        let after = item(10, "com.google.Chrome", x: 714, index: 1)
        let sibling = item(10, "com.google.Chrome", x: 714, index: 0)
        #expect(before.isSameItem(as: after))
        #expect(!before.isSameItem(as: sibling))
    }
}

@Suite struct SpacerPlacementTests {
    @Test func spacerOrdersBetweenTheDividerAndTheNextIcon() {
        // Observed preferred positions: divider 503, Karabiner 512. With 513 the spacer
        // landed left of Karabiner; it must lie in (503, 512).
        let position = Divider.spacerPreferredPosition(dividerPreferredPosition: 503)
        #expect(position > 503)
        #expect(position < 504)
    }
}

@Suite struct ExpansionTests {
    /// The built-in display of docs/OBSERVATIONS.md: 1512 points wide, 664 of them right
    /// of the camera housing, so the status area cannot start left of 848.
    let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)
    /// An external display above and right of it, as arranged on the observed machine.
    let external = CGRect(x: 1512, y: -64, width: 1920, height: 1080)

    @Test func groupWidthSpansFromTheLeftmostToTheRightmostIcon() {
        let group = [item(10, "a", x: -4286), item(11, "b", x: -4248, width: 34), item(12, "c", x: -4100)]
        #expect(Divider.groupWidth(group) == 224)
        #expect(Divider.groupWidth([]) == 0)
    }

    @Test func cameraHousingBoundsTheStatusAreaOnTheBuiltInDisplay() {
        let minX = Divider.statusAreaMinX(displayFrame: builtIn, menuTitleFrames: [], unobscuredTopRightWidth: 664)
        #expect(minX == 848)
    }

    @Test func menuTitlesBoundTheStatusAreaOnADisplayWithoutAHousing() {
        let titles = [
            CGRect(x: 1522, y: -64, width: 34, height: 30),
            CGRect(x: 2092, y: -64, width: 48, height: 30),
        ]
        let minX = Divider.statusAreaMinX(displayFrame: external, menuTitleFrames: titles, unobscuredTopRightWidth: nil)
        #expect(minX == 2140)
    }

    @Test func menuTitlesOnAnotherDisplayAreIgnored() {
        let titles = [CGRect(x: 2092, y: -64, width: 48, height: 30)]
        let minX = Divider.statusAreaMinX(displayFrame: builtIn, menuTitleFrames: titles, unobscuredTopRightWidth: 664)
        #expect(minX == 848)
    }

    @Test func groupFitsWhenItsWidthAndClearanceLieRightOfTheBound() {
        // 224 points of icons and 8 of clearance end at 2140 for a divider at 2372.
        #expect(Divider.groupFits(width: 224, dividerFrame: CGRect(x: 2372, y: -64, width: 24, height: 30), statusAreaMinX: 2140))
        #expect(!Divider.groupFits(width: 224, dividerFrame: CGRect(x: 2371, y: -64, width: 24, height: 30), statusAreaMinX: 2140))
    }

    @Test func groupMeasuredOnTheExternalDisplayDoesNotFitBesideTheHousing() {
        // The observed group of ten measured 358 points; on the built-in display the
        // divider sits near 1000, so the group would reach behind the housing at 848.
        let divider = CGRect(x: 1000, y: 0, width: 29, height: 24)
        let minX = Divider.statusAreaMinX(displayFrame: builtIn, menuTitleFrames: [], unobscuredTopRightWidth: 664)
        #expect(!Divider.groupFits(width: 358, dividerFrame: divider, statusAreaMinX: minX))
        let external = CGRect(x: 2896, y: -61, width: 29, height: 24)
        #expect(Divider.groupFits(width: 358, dividerFrame: external, statusAreaMinX: 2140))
    }

    @Test func emptyGroupNeverFits() {
        #expect(!Divider.groupFits(width: 0, dividerFrame: CGRect(x: 3000, y: 0, width: 24, height: 30), statusAreaMinX: 0))
    }
}

@Suite struct HiddenGroupPositionTests {
    // This Mac's layout: a display left of the built-in one, which is main, and an
    // external display right of it, whose menu bar is active.
    let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let external = CGRect(x: 1512, y: -64, width: 1920, height: 1080)
    let divider = CGRect(x: 2896, y: 0, width: 28, height: 30)
    var displays: [CGRect] { [left, builtIn, external] }

    @Test func aGroupWhollyLeftOfTheDividersDisplayIsOffIt() {
        let group = [item(10, "a", x: -2375), item(11, "b", x: -2266)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: divider, displays: displays) == .offDisplay)
    }

    @Test func iconsPushedWithinTheFrameOfADisplayToTheLeftAreOffTheDividersDisplay() {
        // The spacer pushes icons off the external display's left edge; their frames then
        // fall within the left display's bounds, where they are not drawn.
        let group = [item(10, "a", x: -1800), item(11, "b", x: -1700)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: divider, displays: displays) == .offDisplay)
    }

    @Test func aGroupCaughtMidMoveStraddlesTheDisplay() {
        // Measured on the external display 0.66 s after the spacer widened: one icon had
        // moved off the displays and another had not, giving a width of 5,268 points.
        let group = [item(10, "a", x: -2375), item(11, "b", x: 2855)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: divider, displays: displays) == .straddling)
    }

    @Test func aGroupTheSpacerDidNotPushLiesOnTheDisplay() {
        let group = [item(10, "a", x: 2700), item(11, "b", x: 2780)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: divider, displays: displays) == .onDisplay)
    }

    @Test func iconsNotLaidOutDoNotCountEitherWay() {
        let group = [item(10, "a", x: 0, width: 0), item(11, "b", x: 2780)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: divider, displays: displays) == .onDisplay)
    }

    @Test func aDividerOnNoDisplayLeavesThePositionUnknown() {
        let raised = CGRect(x: 2896, y: -200, width: 28, height: 30)
        let group = [item(10, "a", x: 2700)]
        #expect(Divider.hiddenGroupPosition(group, dividerFrame: raised, displays: displays) == .unknown)
    }

    @Test func anEmptyGroupIsOffTheDisplay() {
        #expect(Divider.hiddenGroupPosition([], dividerFrame: divider, displays: displays) == .offDisplay)
    }
}

/// Window frames measured under macOS 26 on a 1920-point display whose top lies at -98.
@Suite struct DrawnStatusItemTests {
    let statusWindows = [
        CGRect(x: -941, y: -98, width: 75, height: 30),
        CGRect(x: -866, y: -98, width: 38, height: 30),
        CGRect(x: 2491, y: -40, width: 75, height: 30),
    ]

    @Test func anItemWhoseWindowControlCenterDrawsIsDrawn() {
        let window = CGRect(x: -941, y: -98, width: 75, height: 30)
        #expect(Divider.isDrawn(windowFrame: window, statusWindowFrames: statusWindows))
    }

    @Test func anItemTurnedOffInTheMenuBarIsNotDrawn() {
        // Turned off, the item's own window is parked 22 points tall at the display's top.
        let parked = CGRect(x: -1995, y: -98, width: 75, height: 22)
        #expect(!Divider.isDrawn(windowFrame: parked, statusWindowFrames: statusWindows))
        let parkedInPlace = CGRect(x: -941, y: -98, width: 75, height: 22)
        #expect(!Divider.isDrawn(windowFrame: parkedInPlace, statusWindowFrames: statusWindows))
    }
}
