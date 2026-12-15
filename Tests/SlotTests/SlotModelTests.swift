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
        data = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.presets.first?.slots.count, LayoutEngine.maxSlotCount)
        XCTAssertTrue(decoded.presets.first?.slots.allSatisfy { $0.label.isEmpty && !$0.isFolder } ?? false)
    }

    func testFolderGeometryAndPanelExpansion() {
        let settings = AppSettings()
        let folder = LayoutEngine.folderGeometry(for: settings)
        XCTAssertEqual(folder.slotCount, 16)
        XCTAssertEqual(folder.rectSize, 4)
        XCTAssertTrue(folder.centers.count == 16)
        XCTAssertTrue(folder.numberKeys.allSatisfy { $0 == nil })

        let rootSize = PanelMetrics.windowSize(for: LayoutEngine.geometry(for: settings))
        let popupSize = PanelMetrics.folderPopupSize(for: settings)
        let expanded = PanelMetrics.panelSize(root: rootSize, folderPopup: popupSize)
        XCTAssertEqual(expanded.width, rootSize.width + PanelMetrics.folderGap + popupSize.width)
        XCTAssertEqual(expanded.height, max(rootSize.height, popupSize.height))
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
