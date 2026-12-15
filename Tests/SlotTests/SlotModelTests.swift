import XCTest
import AppKit
@testable import Slot

final class SlotModelTests: XCTestCase {
    func testLegacySlotJSONDecodesWithEmptyLabelAndNoFolder() throws {
        let data = Data(#"{"icon":"heart.fill","text":"Thanks"}"#.utf8)
        let slot = try JSONDecoder().decode(SlotContent.self, from: data)
        XCTAssertEqual(slot.icon, "heart.fill")
        XCTAssertEqual(slot.text, "Thanks")
        XCTAssertEqual(slot.label, "")
        XCTAssertNil(slot.folderItems)
        XCTAssertFalse(slot.isFolder)
    }

    func testFolderRoundTripAndNestingIsStripped() throws {
        let child = SlotContent(icon: "star.fill", text: "child", label: "Star")
        let nested = SlotContent(
            icon: "folder.fill",
            text: "nested",
            label: "Nested",
            folderItems: [SlotContent(icon: "heart.fill", text: "deep")]
        )
        let folder = SlotContent(
            icon: "folder.fill",
            text: "",
            label: "Work",
            folderItems: [child, nested]
        )
        let data = try JSONEncoder().encode(folder)
        let decoded = try JSONDecoder().decode(SlotContent.self, from: data)
        XCTAssertTrue(decoded.isFolder)
        XCTAssertEqual(decoded.label, "Work")
        XCTAssertEqual(decoded.folderItems?.count, 2)
        XCTAssertEqual(decoded.folderItems?[0], child)
        XCTAssertFalse(decoded.folderItems?[1].isFolder ?? true)
        XCTAssertNil(decoded.folderItems?[1].folderItems)
        XCTAssertEqual(decoded.folderItems?[1].text, "nested")
    }

    func testNormalizedFolderIsClampedAndFilled() {
        let folder = SlotContent(
            icon: "folder.fill",
            folderItems: Array(repeating: SlotContent(), count: 20)
        ).normalized()
        XCTAssertEqual(folder.folderItems?.count, SlotContent.folderCapacity)
        let short = SlotContent(icon: "folder.fill", folderItems: []).normalized()
        XCTAssertEqual(short.folderItems?.count, SlotContent.folderCapacity)
    }

    func testOldSettingsWithoutLabelOrFoldersStillDecode() throws {
        let settings = AppSettings()
        var data = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var presets = try XCTUnwrap(object["presets"] as? [[String: Any]])
        for index in presets.indices {
            var slots = try XCTUnwrap(presets[index]["slots"] as? [[String: Any]])
            for slotIndex in slots.indices {
                slots[slotIndex].removeValue(forKey: "label")
                slots[slotIndex].removeValue(forKey: "folderItems")
            }
            presets[index]["slots"] = slots
        }
        object["presets"] = presets
        object["panelScale"] = 0.75
        object.removeValue(forKey: "folderScale")
        data = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.presets.first?.slots.count, LayoutEngine.maxSlotCount)
        XCTAssertTrue(decoded.presets.first?.slots.allSatisfy { $0.label.isEmpty && !$0.isFolder } ?? false)
        XCTAssertEqual(decoded.folderScale, 0.75, accuracy: 0.0001)

        var independent = decoded
        independent.folderScale = 1.25
        let roundTripped = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(independent))
        XCTAssertEqual(roundTripped.panelScale, 0.75, accuracy: 0.0001)
        XCTAssertEqual(roundTripped.folderScale, 1.25, accuracy: 0.0001)
    }

    func testFolderGeometryAndPanelExpansion() {
        var settings = AppSettings()
        settings.shape = .rectangle
        settings.rectSize = 3
        settings.panelScale = 0.75
        settings.folderScale = 1.2
        let folder = LayoutEngine.folderGeometry(for: settings)
        XCTAssertEqual(folder.slotCount, 16)
        XCTAssertEqual(folder.rectSize, 4)
        XCTAssertTrue(folder.centers.count == 16)
        XCTAssertTrue(folder.numberKeys.allSatisfy { $0 == nil })
        XCTAssertEqual(folder.cellSize, LayoutEngine.folderCellSize * 1.2, accuracy: 0.001)

        let rootGeometry = LayoutEngine.geometry(for: settings)
        let rootSize = PanelMetrics.windowSize(for: rootGeometry)
        XCTAssertEqual(rootGeometry.cellSize, LayoutEngine.panelCellSize * 0.75, accuracy: 0.001)
        let popupSize = PanelMetrics.folderPopupSize(for: settings)
        let visible = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let rootFrame = NSRect(
            x: (visible.width - rootSize.width) / 2,
            y: (visible.height - rootSize.height) / 2,
            width: rootSize.width,
            height: rootSize.height
        )

        func presentation(folderIndex: Int) -> PanelPresentation {
            PanelMetrics.presentation(
                rootFrame: rootFrame,
                rootGeometry: rootGeometry,
                folderIndex: folderIndex,
                popupSize: popupSize,
                visibleFrame: visible
            )
        }

        // Top-left folder opens to the left, top-right to the right.
        let topLeft = presentation(folderIndex: 0)
        let topLeftRootOrigin = topLeft.rootOrigin
        let topLeftPopupOrigin = try! XCTUnwrap(topLeft.popupOrigin)
        let rootEdgePadding = (rootSize.width - rootGeometry.areaSize.width) / 2
        let rootVerticalPadding = (rootSize.height - rootGeometry.areaSize.height) / 2
        XCTAssertEqual(
            topLeftPopupOrigin.x + popupSize.width + PanelMetrics.folderGap,
            topLeftRootOrigin.x + rootEdgePadding,
            accuracy: 0.001
        )
        XCTAssertEqual(
            topLeft.windowFrame.minX,
            rootFrame.minX + rootEdgePadding - PanelMetrics.folderGap - popupSize.width,
            accuracy: 0.001
        )
        XCTAssertEqual(topLeft.windowFrame.minX + topLeft.rootOrigin.x, rootFrame.minX, accuracy: 0.001)
        XCTAssertEqual(topLeft.windowFrame.maxY - topLeft.rootOrigin.y, rootFrame.maxY, accuracy: 0.001)

        let topRight = presentation(folderIndex: 2)
        XCTAssertEqual(
            topRight.popupOrigin?.x ?? 0,
            topRight.rootOrigin.x + rootSize.width - rootEdgePadding + PanelMetrics.folderGap,
            accuracy: 0.001
        )

        // Top-middle opens above; bottom-middle opens below.
        let topMiddle = presentation(folderIndex: 1)
        XCTAssertEqual(
            topMiddle.popupOrigin!.y + popupSize.height + PanelMetrics.folderGap,
            topMiddle.rootOrigin.y + rootVerticalPadding,
            accuracy: 0.001
        )
        let bottomMiddle = presentation(folderIndex: 7)
        XCTAssertEqual(
            bottomMiddle.popupOrigin!.y,
            bottomMiddle.rootOrigin.y + rootSize.height - rootVerticalPadding + PanelMetrics.folderGap,
            accuracy: 0.001
        )

        // Every placement stays inside the screen bounds and inside its window.
        for index in [0, 1, 2, 3, 4, 5, 6, 7, 8] {
            let result = presentation(folderIndex: index)
            XCTAssertGreaterThanOrEqual(result.windowFrame.minX, visible.minX + PanelMetrics.folderScreenMargin)
            XCTAssertGreaterThanOrEqual(result.windowFrame.minY, visible.minY + PanelMetrics.folderScreenMargin)
            XCTAssertLessThanOrEqual(result.windowFrame.maxX, visible.maxX - PanelMetrics.folderScreenMargin)
            XCTAssertLessThanOrEqual(result.windowFrame.maxY, visible.maxY - PanelMetrics.folderScreenMargin)
            let popupOrigin = try! XCTUnwrap(result.popupOrigin)
            XCTAssertGreaterThanOrEqual(popupOrigin.x, 0)
            XCTAssertGreaterThanOrEqual(popupOrigin.y, 0)
            XCTAssertLessThanOrEqual(popupOrigin.x + popupSize.width, result.windowFrame.width)
            XCTAssertLessThanOrEqual(popupOrigin.y + popupSize.height, result.windowFrame.height)
        }

        // A stronger folder scale changes the card, not the root geometry.
        settings.folderScale = 1.5
        XCTAssertGreaterThan(PanelMetrics.folderPopupSize(for: settings).width, popupSize.width)
        XCTAssertEqual(PanelMetrics.windowSize(for: LayoutEngine.geometry(for: settings)).width, rootSize.width, accuracy: 0.001)
    }

    func testIconLibraryIsLargeAndDeduplicated() {
        let symbolCandidates = IconLibrary.groups(for: .symbols).flatMap(\.candidates)
        let emojiCandidates = IconLibrary.groups(for: .emoji).flatMap(\.candidates)
        XCTAssertGreaterThanOrEqual(symbolCandidates.count, 300)
        XCTAssertGreaterThanOrEqual(emojiCandidates.count, 300)
        XCTAssertEqual(Set(symbolCandidates.map(\.icon)).count, symbolCandidates.count)
        XCTAssertEqual(Set(emojiCandidates.map(\.icon)).count, emojiCandidates.count)
        let missingSymbols = symbolCandidates.map(\.icon).filter {
            NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil
        }
        XCTAssertEqual(missingSymbols, [])
        XCTAssertFalse(IconLibrary.filteredGroups(for: .symbols, query: "folder").isEmpty)
        XCTAssertFalse(IconLibrary.filteredGroups(for: .emoji, query: "咖啡").isEmpty)
        XCTAssertTrue(IconLibrary.filteredGroups(for: .symbols, query: "no-such-icon-xyz").isEmpty)
    }
}
