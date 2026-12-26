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

    func testFolderRoundTripKeepsTwoLevelsAndStripsDeeperNesting() throws {
        let child = SlotContent(icon: "star.fill", text: "child", label: "Star")
        let deepChild = SlotContent(icon: "heart.fill", text: "deep")
        let tooDeep = SlotContent(
            icon: "folder.fill",
            text: "too deep",
            folderItems: [SlotContent(icon: "star.fill", text: "level 3 child")]
        )
        let nested = SlotContent(
            icon: "folder.fill",
            text: "",
            label: "Nested",
            folderItems: [deepChild, tooDeep],
            folderCapacity: 2,
            folderColumns: 2
        )
        let folder = SlotContent(
            icon: "folder.fill",
            text: "",
            label: "Work",
            folderItems: [child, nested],
            folderCapacity: 2,
            folderColumns: 2
        )
        let data = try JSONEncoder().encode(folder)
        let decoded = try JSONDecoder().decode(SlotContent.self, from: data)
        XCTAssertTrue(decoded.isFolder)
        XCTAssertEqual(decoded.label, "Work")
        XCTAssertEqual(decoded.folderItems?.count, 2)
        XCTAssertEqual(decoded.folderItems?[0], child)
        let decodedNested = try XCTUnwrap(decoded.folderItems?[1])
        XCTAssertTrue(decodedNested.isFolder)
        XCTAssertEqual(decodedNested.label, "Nested")
        XCTAssertEqual(decodedNested.folderItems?.count, 2)
        XCTAssertEqual(decodedNested.folderItems?[0], deepChild)
        let flattened = try XCTUnwrap(decodedNested.folderItems?[1])
        XCTAssertFalse(flattened.isFolder)
        XCTAssertNil(flattened.folderItems)
        XCTAssertEqual(flattened.text, "too deep")
    }

    func testNormalizedFolderIsClampedAndFilled() {
        let folder = SlotContent(
            icon: "folder.fill",
            folderItems: Array(repeating: SlotContent(), count: 20)
        ).normalized()
        XCTAssertEqual(folder.folderItems?.count, SlotContent.maxFolderCapacity)
        XCTAssertEqual(folder.effectiveFolderCapacity, 16)
        XCTAssertEqual(folder.effectiveFolderColumns, 4)
        let short = SlotContent(icon: "folder.fill", folderItems: []).normalized()
        XCTAssertEqual(short.folderItems?.count, SlotContent.maxFolderCapacity)

        let custom = SlotContent(
            icon: "folder.fill",
            folderItems: Array(repeating: SlotContent(icon: "star.fill", text: "x"), count: 16),
            folderCapacity: 5,
            folderColumns: 2
        ).normalized()
        XCTAssertEqual(custom.folderItems?.count, 5)
        XCTAssertEqual(custom.effectiveFolderCapacity, 5)
        XCTAssertEqual(custom.effectiveFolderColumns, 2)

        let clamped = SlotContent(
            icon: "folder.fill",
            folderItems: [],
            folderCapacity: 99,
            folderColumns: 99
        ).normalized()
        XCTAssertEqual(clamped.effectiveFolderCapacity, 16)
        XCTAssertEqual(clamped.effectiveFolderColumns, 4)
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
        let folderContent = SlotContent(
            icon: "folder.fill",
            folderItems: (0..<16).map { SlotContent(icon: "star.fill", text: "child \($0)") }
        ).normalized()
        let folder = try! XCTUnwrap(LayoutEngine.folderVisibleGeometry(for: folderContent, settings: settings))
        XCTAssertEqual(folder.slotCount, 16)
        XCTAssertEqual(folder.rectSize, 4)
        XCTAssertTrue(folder.centers.count == 16)
        XCTAssertTrue(folder.numberKeys.allSatisfy { $0 == nil })
        XCTAssertEqual(folder.cellSize, LayoutEngine.folderCellSize * 1.2, accuracy: 0.001)

        let rootGeometry = LayoutEngine.geometry(for: settings)
        let rootSize = PanelMetrics.windowSize(for: rootGeometry)
        XCTAssertEqual(rootGeometry.cellSize, LayoutEngine.panelCellSize * 0.75, accuracy: 0.001)
        let popupSize = PanelMetrics.folderPopupSize(for: settings, folder: folderContent)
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
        XCTAssertGreaterThan(PanelMetrics.folderPopupSize(for: settings, folder: folderContent).width, popupSize.width)
        XCTAssertEqual(PanelMetrics.windowSize(for: LayoutEngine.geometry(for: settings)).width, rootSize.width, accuracy: 0.001)
    }

    func testFolderVisibleChildrenAreCompactedByConfiguredColumnCount() throws {
        var items = Array(repeating: SlotContent.empty, count: 9)
        items[0] = SlotContent(icon: "envelope.fill", text: "one")
        items[2] = SlotContent(icon: "calendar", text: "two")
        items[8] = SlotContent(icon: "star.fill", text: "three")

        var folder = SlotContent(
            icon: "folder.fill",
            folderItems: items,
            folderCapacity: 9,
            folderColumns: 4
        ).normalized()
        XCTAssertEqual(folder.folderItems?.count, 9)
        XCTAssertEqual(folder.effectiveFolderColumns, 4)
        XCTAssertEqual(folder.visibleFolderIndices, [0, 2, 8])
        XCTAssertEqual(folder.visibleFolderItems.map(\.text), ["one", "two", "three"])

        let settings = AppSettings()
        let geometry = try XCTUnwrap(LayoutEngine.folderVisibleGeometry(for: folder, settings: settings))
        XCTAssertEqual(geometry.slotCount, 3)
        XCTAssertEqual(geometry.rectSize, 3, "columns are limited by the three visible children")
        XCTAssertEqual(geometry.centers.map(\.y), Array(repeating: geometry.cellSize / 2, count: 3))

        folder.folderColumns = 2
        let wrapped = try XCTUnwrap(LayoutEngine.folderVisibleGeometry(for: folder.normalized(), settings: settings))
        XCTAssertEqual(wrapped.slotCount, 3)
        XCTAssertEqual(wrapped.rectSize, 2)
        XCTAssertGreaterThan(wrapped.areaSize.height, geometry.areaSize.height)

        let empty = SlotContent(icon: "folder.fill", folderItems: Array(repeating: .empty, count: 4)).normalized()
        XCTAssertTrue(empty.visibleFolderItems.isEmpty)
        XCTAssertNil(LayoutEngine.folderVisibleGeometry(for: empty, settings: settings))
    }

    func testNestedFolderPanelPresentationAnchorsSecondPopup() throws {
        var settings = AppSettings()
        settings.shape = .rectangle
        settings.rectSize = 3
        settings.folderScale = 1.0
        let deepItem = SlotContent(icon: "star.fill", text: "deep")
        let subfolder = SlotContent(
            icon: "folder.fill",
            folderItems: [deepItem],
            folderCapacity: 1,
            folderColumns: 1
        )
        let rootFolder = SlotContent(
            icon: "folder.fill",
            folderItems: [SlotContent(icon: "heart.fill", text: "child"), subfolder],
            folderCapacity: 2,
            folderColumns: 2
        ).normalized()
        let rootGeometry = LayoutEngine.geometry(for: settings)
        let rootSize = PanelMetrics.windowSize(for: rootGeometry)
        let rootFrame = NSRect(origin: .zero, size: rootSize)
        let visible = NSRect(x: -2000, y: -2000, width: 5000, height: 4000)
        let popupSize = PanelMetrics.folderPopupSize(for: settings, folder: rootFolder)
        let nested = try XCTUnwrap(rootFolder.folderItems?[1])
        let subfolderSize = PanelMetrics.folderPopupSize(for: settings, folder: nested)
        let anchor = try XCTUnwrap(
            PanelMetrics.folderPopupAnchorRect(
                for: rootFolder,
                rawItemIndex: 1,
                settings: settings
            )
        )

        let result = PanelMetrics.presentation(
            rootFrame: rootFrame,
            rootGeometry: rootGeometry,
            folderIndex: 0,
            popupSize: popupSize,
            visibleFrame: visible,
            subfolderIndex: 1,
            subfolderSize: subfolderSize,
            subfolderAnchorInPopup: anchor
        )
        let popupOrigin = try XCTUnwrap(result.popupOrigin)
        let subOrigin = try XCTUnwrap(result.subfolderPopupOrigin)
        let popupRect = NSRect(
            x: result.windowFrame.minX + popupOrigin.x,
            y: result.windowFrame.maxY - popupOrigin.y - popupSize.height,
            width: popupSize.width,
            height: popupSize.height
        )
        let subRect = NSRect(
            x: result.windowFrame.minX + subOrigin.x,
            y: result.windowFrame.maxY - subOrigin.y - subfolderSize.height,
            width: subfolderSize.width,
            height: subfolderSize.height
        )
        XCTAssertEqual(result.subfolderPopupSize, subfolderSize)
        XCTAssertTrue(result.windowFrame.contains(subRect))
        XCTAssertFalse(popupRect.intersects(subRect), "second-level card should avoid the parent card")
        XCTAssertGreaterThanOrEqual(anchor.minX, 0)
        XCTAssertGreaterThanOrEqual(anchor.minY, 0)

        // A deeper folder is flattened by normalization.
        let tooDeep = SlotContent(
            icon: "folder.fill",
            text: "kept text",
            folderItems: [SlotContent(icon: "heart.fill", text: "lost child")]
        )
        let flattened = tooDeep.normalized(remainingFolderLevels: 0)
        XCTAssertFalse(flattened.isFolder)
        XCTAssertEqual(flattened.text, "kept text")
    }

    func testFolderCapacityAndColumnsSurviveCodingAndDefaults() throws {
        let folder = SlotContent(
            icon: "folder.fill",
            folderItems: Array(repeating: SlotContent(icon: "star.fill", text: "child"), count: 8),
            folderCapacity: 5,
            folderColumns: 2
        ).normalized()
        let decoded = try JSONDecoder().decode(SlotContent.self, from: JSONEncoder().encode(folder))
        XCTAssertEqual(decoded.folderCapacity, 5)
        XCTAssertEqual(decoded.folderColumns, 2)
        XCTAssertEqual(decoded.folderItems?.count, 5)

        let legacy = Data(#"{"icon":"folder.fill","text":"","folderItems":[{"icon":"heart.fill","text":"a"}]}"#.utf8)
        let legacyDecoded = try JSONDecoder().decode(SlotContent.self, from: legacy).normalized()
        XCTAssertEqual(legacyDecoded.folderCapacity, 16)
        XCTAssertEqual(legacyDecoded.folderColumns, 4)
        XCTAssertEqual(legacyDecoded.folderItems?.count, 16)
    }

    func testDragAndDropReordersAndMovesSlotsAcrossFolders() {
        var preset = AppPreset(name: "Test", slots: [
            SlotContent(icon: "heart.fill", text: "root0"),
            SlotContent(
                icon: "folder.fill",
                text: "",
                folderItems: [
                    SlotContent(icon: "envelope.fill", text: "child0"),
                    SlotContent.empty,
                    SlotContent(icon: "calendar", text: "child2")
                ],
                folderCapacity: 3,
                folderColumns: 2
            ),
            SlotContent(icon: "star.fill", text: "root2"),
            SlotContent.empty
        ])

        // Root reorder.
        preset.moveRootItem(from: 2, to: 3)
        XCTAssertEqual(preset.slots[2], .empty)
        XCTAssertEqual(preset.slots[3].text, "root2")

        // Folder child reorder.
        preset.moveFolderItem(folderIndex: 1, from: 0, to: 2)
        XCTAssertEqual(preset.slots[1].folderItems?[0], .empty)
        XCTAssertEqual(preset.slots[1].folderItems?[1].text, "child2")
        XCTAssertEqual(preset.slots[1].folderItems?[2].text, "child0")

        // Root normal into first empty folder child.
        let rootBefore = preset.slots[0]
        XCTAssertTrue(preset.drop(.root(0), on: [1]))
        XCTAssertEqual(preset.slots[0], .empty)
        XCTAssertEqual(preset.slots[1].folderItems?[0], rootBefore)

        // A folder child can be dragged onto another root folder; it is placed
        // into the root folder's first free child position without exceeding
        // the two-level folder limit.
        preset.slots[1].folderItems?[1] = SlotContent(
            icon: "folder.fill",
            folderItems: [SlotContent(icon: "star.fill", text: "nested child")],
            folderCapacity: 1,
            folderColumns: 1
        )
        preset.slots.append(SlotContent(icon: "folder.fill", folderItems: [.empty], folderCapacity: 1, folderColumns: 1))
        let newFolderIndex = preset.slots.count - 1
        XCTAssertTrue(preset.drop(.item(path: [1, 1]), on: [newFolderIndex]))
        XCTAssertEqual(preset.slots[newFolderIndex].folderItems?.first?.folderItems?.first?.text, "nested child")
        XCTAssertEqual(preset.slots[1].folderItems?[1], .empty)

        // Child out to an empty root slot.
        let childBefore = preset.slots[1].folderItems![0]
        XCTAssertTrue(preset.drop(.item(path: [1, 0]), on: [0]))
        XCTAssertEqual(preset.slots[0], childBefore)
        XCTAssertEqual(preset.slots[1].folderItems?[0], .empty)

        // Child out to an occupied normal root slot swaps the two.
        let childBeforeSwap = try! XCTUnwrap(preset.slots[1].folderItems?[2])
        let rootBeforeSwap = preset.slots[3]
        XCTAssertTrue(preset.drop(.item(path: [1, 2]), on: [3]))
        XCTAssertEqual(preset.slots[3], childBeforeSwap)
        XCTAssertEqual(preset.slots[1].folderItems?[2], rootBeforeSwap)

        // A root normal dropped onto an occupied child swaps with that child.
        let rootBeforeSpecific = preset.slots[0]
        XCTAssertTrue(preset.drop(.root(0), on: [1, 2]))
        XCTAssertEqual(preset.slots[0], rootBeforeSwap)
        XCTAssertEqual(preset.slots[1].folderItems?[2], rootBeforeSpecific)

        // A child cannot be dropped onto its own parent folder.
        XCTAssertFalse(preset.drop(.item(path: [1, 2]), on: [1]))
    }

    func testDropIntoSecondLevelFolderAndNestingLimit() throws {
        let normal = SlotContent(icon: "star.fill", text: "normal")
        let subfolder = SlotContent(
            icon: "folder.fill",
            folderItems: [
                SlotContent(icon: "heart.fill", text: "a"),
                .empty,
                .empty
            ],
            folderCapacity: 3,
            folderColumns: 2
        )
        var preset = AppPreset(name: "Nested", slots: [
            SlotContent(
                icon: "folder.fill",
                folderItems: [subfolder, .empty, .empty, .empty],
                folderCapacity: 4,
                folderColumns: 2
            ),
            normal,
            .empty,
            .empty
        ])

        // Root normal into a second-level folder fills its first empty slot.
        XCTAssertTrue(preset.drop(.root(1), on: [0, 0]))
        XCTAssertEqual(preset.slots[1], .empty)
        XCTAssertEqual(preset.slots[0].folderItems?[0].folderItems?[1], normal)

        // A grandchild can be dragged out to another child in its parent folder.
        XCTAssertTrue(preset.drop(.item(path: [0, 0, 1]), on: [0, 1]))
        XCTAssertEqual(preset.slots[0].folderItems?[1], normal)
        XCTAssertEqual(preset.slots[0].folderItems?[0].folderItems?[1], .empty)

        // A folder child can be dragged into another root folder; the moved
        // folder is still only at level 2, never level 3.
        let otherRootFolder = SlotContent(
            icon: "folder.fill",
            folderItems: [SlotContent(icon: "envelope.fill", text: "mail"), .empty],
            folderCapacity: 2,
            folderColumns: 2
        )
        preset.slots[2] = otherRootFolder
        XCTAssertTrue(preset.drop(.item(path: [0, 0]), on: [2]))
        XCTAssertTrue(preset.slots[2].folderItems?[1].isFolder ?? false)
        XCTAssertEqual(preset.slots[2].folderItems?[1].folderItems?[0].text, "a")
        XCTAssertFalse(preset.slots[2].folderItems?[1].folderItems?.contains(where: \.isFolder) ?? true)
        XCTAssertEqual(preset.slots[0].folderItems?[0], .empty)

        // Dropping a folder onto one of its descendants is rejected.
        XCTAssertFalse(preset.drop(.item(path: [2]), on: [2, 0]))

        // A top-level folder dropped onto another top-level folder becomes a
        // level-2 folder when the target has room.
        var rootNesting = AppPreset(name: "Root nesting", slots: [
            SlotContent(
                icon: "folder.fill",
                folderItems: [SlotContent(icon: "heart.fill", text: "in folder A")],
                folderCapacity: 1,
                folderColumns: 1
            ),
            .empty,
            SlotContent(
                icon: "folder.fill",
                folderItems: [.empty],
                folderCapacity: 1,
                folderColumns: 1
            )
        ])
        XCTAssertTrue(rootNesting.drop(.root(0), on: [2]))
        XCTAssertEqual(rootNesting.slots[0], .empty)
        let nested = try XCTUnwrap(rootNesting.slots[2].folderItems?.first)
        XCTAssertTrue(nested.isFolder)
        XCTAssertEqual(nested.folderItems?.first?.text, "in folder A")
    }

    func testPresetDragPayloadRoundTripsPaths() {
        for path in [[0], [2, 1], [2, 1, 3]] {
            let payload = PresetDragPayload(path: path)
            XCTAssertNotNil(payload)
            XCTAssertEqual(payload?.path, path)
            XCTAssertEqual(PresetDragPayload(token: payload?.token ?? ""), payload)
        }
        XCTAssertNil(PresetDragPayload(path: []))
        XCTAssertNil(PresetDragPayload(path: [0, 1, 2, 3]))
        XCTAssertNil(PresetDragPayload(token: "slot-path:0.1.2.3"))
        XCTAssertEqual(PresetDragPayload(token: "slot-root:4"), .root(4))
        XCTAssertEqual(PresetDragPayload(token: "slot-child:2:5"), .item(path: [2, 5]))
    }

    func testCompactKeepsConfiguredOrderAndMovesPlaceholdersToEnd() {
        var preset = AppPreset(name: "Test", slots: [
            .empty,
            SlotContent(icon: "heart.fill", text: "a"),
            .empty,
            SlotContent(icon: "star.fill", text: "b")
        ])
        preset.compactRootSlots()
        XCTAssertEqual(preset.slots.prefix(2).map(\.text), ["a", "b"])
        XCTAssertTrue(preset.slots.dropFirst(2).allSatisfy { !$0.isConfigured })

        preset.slots[0] = SlotContent(
            icon: "folder.fill",
            folderItems: [
                .empty,
                SlotContent(icon: "envelope.fill", text: "mail"),
                .empty,
                SlotContent(icon: "calendar", text: "meeting")
            ],
            folderCapacity: 4,
            folderColumns: 2
        )
        preset.compactFolderItems(folderIndex: 0)
        XCTAssertEqual(preset.slots[0].folderItems?.prefix(2).map(\.text), ["mail", "meeting"])
        XCTAssertEqual(preset.slots[0].folderItems?.count, 4)
        XCTAssertTrue(preset.slots[0].folderItems?.dropFirst(2).allSatisfy { !$0.isConfigured } ?? false)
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

    // MARK: - Preset undo / redo

    func testPresetUndoRedoRestoresSnapshotsAndNewEditsClearRedo() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-undo-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        let original = model.settings.presets
        XCTAssertFalse(model.canUndo)
        XCTAssertFalse(model.canRedo)

        model.recordPresetUndo()
        model.settings.presets[0].slots[0].text = "first"
        model.recordPresetUndo()
        model.settings.presets[0].slots[0].text = "second"
        XCTAssertTrue(model.canUndo)

        model.undoPresetEdit()
        XCTAssertEqual(model.settings.presets[0].slots[0].text, "first")
        XCTAssertTrue(model.canUndo)
        XCTAssertTrue(model.canRedo)

        model.undoPresetEdit()
        XCTAssertEqual(model.settings.presets, original)
        XCTAssertFalse(model.canUndo)

        model.redoPresetEdit()
        XCTAssertEqual(model.settings.presets[0].slots[0].text, "first")

        // A new edit starts a new branch and discards the stale redo snapshot.
        model.settings.presets[0].slots[1].text = "typed"
        XCTAssertFalse(model.canRedo)

        model.undoPresetEdit()
        XCTAssertEqual(model.settings.presets, original)
        XCTAssertFalse(model.canUndo)
    }

    func testAddingAndDeletingPresetsIsUndoable() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-undo-presets-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        let initialCount = model.settings.presets.count

        model.addAppPreset(bundleID: "com.example.app", name: "Example")
        XCTAssertEqual(model.settings.presets.count, initialCount + 1)
        XCTAssertTrue(model.canUndo)

        model.deletePreset(id: model.settings.presets.last!.id)
        XCTAssertEqual(model.settings.presets.count, initialCount)

        model.undoPresetEdit()
        XCTAssertEqual(model.settings.presets.count, initialCount + 1)
        model.undoPresetEdit()
        XCTAssertEqual(model.settings.presets.count, initialCount)
        XCTAssertFalse(model.settings.presets.contains { $0.bundleID == "com.example.app" })
    }

    // MARK: - Dynamic text

    private func fixedDate() throws -> (Date, Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let components = DateComponents(
            year: 2026, month: 12, day: 18, hour: 21, minute: 5, second: 30
        )
        let date = try XCTUnwrap(calendar.date(from: components))
        return (date, calendar)
    }

    func testDynamicDateAndTimeFormatsArePerOccurrence() throws {
        let (date, calendar) = try fixedDate()
        let locale = Locale(identifier: "en_US_POSIX")
        func render(_ template: String) -> String {
            DynamicText.render(template, now: date, calendar: calendar, locale: locale)
        }

        XCTAssertEqual(render("{date:yyyy-MM-dd}"), "2026-12-18")
        XCTAssertEqual(render("{date:yyyy年M月d日}"), "2026年12月18日")
        XCTAssertEqual(render("{time:HH:mm}"), "21:05")
        XCTAssertEqual(render("{time:HH:mm:ss}"), "21:05:30")
        XCTAssertEqual(render("{datetime:yyyy-MM-dd HH:mm}"), "2026-12-18 21:05")
        XCTAssertEqual(render("{date:EEEE}"), "Friday")

        // A missing or empty format falls back to the documented default.
        XCTAssertEqual(render("{date}"), "2026-12-18")
        XCTAssertEqual(render("{time}"), "21:05")
        XCTAssertEqual(render("{datetime}"), "2026-12-18 21:05")
        XCTAssertEqual(render("{date:}"), "2026-12-18")

        // The same keyword can use different formats in the same template.
        XCTAssertEqual(
            render("开始：{date:yyyy/MM/dd} {time:HH:mm}；截止：{date:M月d日}"),
            "开始：2026/12/18 21:05；截止：12月18日"
        )
    }

    func testDynamicCalculatorArithmetic() {
        XCTAssertEqual(DynamicText.calculate("1+2*3"), "7")
        XCTAssertEqual(DynamicText.calculate("(1+2)*3"), "9")
        XCTAssertEqual(DynamicText.calculate("10-4-3"), "3")
        XCTAssertEqual(DynamicText.calculate("0.1+0.2"), "0.3")
        XCTAssertEqual(DynamicText.calculate("10/4"), "2.5")
        XCTAssertEqual(DynamicText.calculate("2^10"), "1024")
        XCTAssertEqual(DynamicText.calculate("2^3^2"), "512")
        XCTAssertEqual(DynamicText.calculate("-3 + 5"), "2")
        XCTAssertEqual(DynamicText.calculate("6×7"), "42")
        XCTAssertEqual(DynamicText.calculate("8÷2"), "4")
        XCTAssertEqual(DynamicText.calculate("200 * 10%"), "20")
        XCTAssertEqual(DynamicText.calculate("(1200 + 300) * 0.8"), "1200")
        XCTAssertEqual(DynamicText.calculate("1/3"), "0.3333333333")

        XCTAssertNil(DynamicText.calculate("1/0"))
        XCTAssertNil(DynamicText.calculate("1+"))
        XCTAssertNil(DynamicText.calculate("(1+2"))
        XCTAssertNil(DynamicText.calculate("abc"))
        XCTAssertNil(DynamicText.calculate("2^1.5"))
        XCTAssertNil(DynamicText.calculate(""))
    }

    func testDynamicTextLeavesUnknownAndEscapedBracesAlone() {
        XCTAssertEqual(DynamicText.render("Hello, world"), "Hello, world")
        XCTAssertEqual(DynamicText.render(#"{"a": 1, "b": {2}}"#), #"{"a": 1, "b": {2}}"#)
        XCTAssertEqual(DynamicText.render("{unknown:format}"), "{unknown:format}")
        XCTAssertEqual(DynamicText.render("{calc:1/0}"), "{calc:1/0}")
        XCTAssertEqual(DynamicText.render(#"\{date:yyyy-MM-dd}"#), "{date:yyyy-MM-dd}")
        XCTAssertEqual(DynamicText.render(#"C:\Users\name"#), #"C:\Users\name"#)

        let rendered = DynamicText.render("预算 {calc:(1200 + 300) * 0.8} 元，共 {calc:3*4} 项")
        XCTAssertEqual(rendered, "预算 1200 元，共 12 项")
    }

    func testBareCalculatorPlaceholderAsksForExpressionAtInsertTime() {
        XCTAssertTrue(DynamicText.requiresCalculatorInput("预算 {calc} 元"))
        XCTAssertTrue(DynamicText.requiresCalculatorInput("{calc}"))
        XCTAssertTrue(DynamicText.requiresCalculatorInput("{calc:  }"))
        XCTAssertFalse(DynamicText.requiresCalculatorInput("{calc:1+2}"))
        XCTAssertFalse(DynamicText.requiresCalculatorInput(#"\{calc}"#))
        XCTAssertFalse(DynamicText.requiresCalculatorInput("{unknown}"))
        XCTAssertFalse(DynamicText.requiresCalculatorInput("plain text"))

        XCTAssertEqual(
            DynamicText.render("预算 {calc} 元", calculator: "(1200 + 300) * 0.8"),
            "预算 1200 元"
        )
        XCTAssertEqual(DynamicText.render("{calc} + {calc:1+1}", calculator: "2*3"), "6 + 2")
        // Without an expression the placeholder is left as written.
        XCTAssertEqual(DynamicText.render("预算 {calc} 元"), "预算 {calc} 元")
        XCTAssertEqual(DynamicText.render("预算 {calc} 元", calculator: "1/0"), "预算 {calc} 元")
    }

    // MARK: - Cursor marker, extended placeholders, search & capture

    func testCursorMarkerReportsUTF16OffsetAndIsStripped() throws {
        let (date, calendar) = try fixedDate()
        let locale = Locale(identifier: "en_US_POSIX")

        let plain = DynamicText.renderWithCursor("Hello {|}world")
        XCTAssertEqual(plain.text, "Hello world")
        XCTAssertEqual(plain.cursorUTF16Offset, 6)

        let dated = DynamicText.renderWithCursor(
            "日期 {date:yyyy-MM-dd} {|}结束",
            now: date,
            calendar: calendar,
            locale: locale
        )
        XCTAssertEqual(dated.text, "日期 2026-12-18 结束")
        XCTAssertEqual(dated.cursorUTF16Offset, 14)
        XCTAssertEqual(dated.text.utf16.count - dated.cursorUTF16Offset!, 2)

        let emoji = DynamicText.renderWithCursor("😀{|}abc")
        XCTAssertEqual(emoji.text, "😀abc")
        XCTAssertEqual(emoji.cursorUTF16Offset, 2)

        let multiple = DynamicText.renderWithCursor("a{|}b{|}c")
        XCTAssertEqual(multiple.text, "abc")
        XCTAssertEqual(multiple.cursorUTF16Offset, 1)

        let escaped = DynamicText.renderWithCursor("\\{|}")
        XCTAssertEqual(escaped.text, "{|}")
        XCTAssertNil(escaped.cursorUTF16Offset)

        XCTAssertNil(DynamicText.renderWithCursor("no marker").cursorUTF16Offset)
        XCTAssertEqual(DynamicText.render("A {|} B"), "A  B")
    }

    func testClipboardRandomAndUUIDPlaceholders() {
        XCTAssertEqual(DynamicText.render("Hi {clipboard}/{clipboard}!", clipboard: "Ray"), "Hi Ray/Ray!")
        XCTAssertEqual(DynamicText.render("Hi {clipboard}!"), "Hi {clipboard}!")
        XCTAssertEqual(DynamicText.render("Hi {clipboard}!", clipboard: ""), "Hi !")

        let random = DynamicText.render("{random:red|green|blue}")
        XCTAssertTrue(["red", "green", "blue"].contains(random))
        XCTAssertEqual(DynamicText.render("{random:only}"), "only")
        XCTAssertEqual(DynamicText.render("{random:}"), "{random:}")

        let uuid = DynamicText.render("{uuid}")
        XCTAssertEqual(uuid.count, 36)
        XCTAssertNotNil(UUID(uuidString: uuid))
        XCTAssertEqual(uuid, uuid.lowercased())
        XCTAssertNotEqual(uuid, DynamicText.render("{uuid}"))
    }

    func testDateAndTimeOffsets() throws {
        let (date, calendar) = try fixedDate()
        let locale = Locale(identifier: "en_US_POSIX")
        func render(_ template: String) -> String {
            DynamicText.render(template, now: date, calendar: calendar, locale: locale)
        }

        XCTAssertEqual(render("{date+1d:yyyy-MM-dd}"), "2026-12-19")
        XCTAssertEqual(render("{date-1mo:yyyy-MM-dd}"), "2026-11-18")
        XCTAssertEqual(render("{date+1w:yyyy-MM-dd}"), "2026-12-25")
        XCTAssertEqual(render("{date+1y:yyyy-MM-dd}"), "2027-12-18")
        XCTAssertEqual(render("{date+7d}"), "2026-12-25")
        XCTAssertEqual(render("{time+30m:HH:mm}"), "21:35")
        XCTAssertEqual(render("{time-1h:HH:mm}"), "20:05")
        XCTAssertEqual(render("{datetime+2h:yyyy-MM-dd HH:mm}"), "2026-12-18 23:05")
        XCTAssertEqual(render("{datetime+90m:yyyy-MM-dd HH:mm}"), "2026-12-18 22:35")

        // Units that do not apply to the token kind leave it untouched.
        XCTAssertEqual(render("{date+2h:yyyy-MM-dd}"), "{date+2h:yyyy-MM-dd}")
        XCTAssertEqual(render("{time+1mo:HH:mm}"), "{time+1mo:HH:mm}")
    }

    func testPostInsertActionAndNewSettingsFieldsSurviveCoding() throws {
        let legacy = try JSONDecoder().decode(
            SlotContent.self,
            from: Data(#"{"icon":"heart.fill","text":"Thanks"}"#.utf8)
        )
        XCTAssertEqual(legacy.postInsert, .none)

        var slot = SlotContent(icon: "star.fill", text: "hi")
        slot.postInsert = .tab
        let decodedSlot = try JSONDecoder().decode(SlotContent.self, from: try JSONEncoder().encode(slot))
        XCTAssertEqual(decodedSlot.postInsert, .tab)
        XCTAssertEqual(decodedSlot.text, "hi")

        let legacySettings = Data(
            #"{"shape":"circle","rectSize":3,"circleCount":8,"slotColor":{"r":1,"g":1,"b":1,"a":1},"highlightColor":{"r":0,"g":0,"b":1,"a":1},"textColor":{"r":0,"g":0,"b":0,"a":1},"panelScale":1,"language":"chinese","presets":[]}"#.utf8
        )
        let decodedSettings = try JSONDecoder().decode(AppSettings.self, from: legacySettings)
        XCTAssertNil(decodedSettings.captureShortcut)
        XCTAssertTrue(decodedSettings.recentSlots.isEmpty)
        XCTAssertTrue(decodedSettings.restoreClipboard)

        var updated = decodedSettings
        updated.captureShortcut = Shortcut(keyCode: 1, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "S")
        updated.recentSlots = [RecentSlot(presetID: UUID(), path: [1, 2])]
        let roundTrip = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(updated))
        XCTAssertEqual(roundTrip.captureShortcut, updated.captureShortcut)
        XCTAssertEqual(roundTrip.recentSlots, updated.recentSlots)
    }

    func testRecentSlotsSearchAndQuickCapture() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-capture-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        let presetID = model.globalPresetID

        model.recordRecentUse(presetID: presetID, path: [0])
        model.recordRecentUse(presetID: presetID, path: [1])
        model.recordRecentUse(presetID: presetID, path: [0])
        XCTAssertEqual(model.settings.recentSlots.map(\.path), [[0], [1]])

        // Use a clean global preset so the first free visible slot is index 1.
        var settings = model.settings
        settings.shape = .rectangle
        settings.rectSize = 3
        let globalIndex = try XCTUnwrap(settings.presets.firstIndex(where: { $0.isGlobal }))
        settings.presets[globalIndex].slots = (0..<16).map { index in
            index == 0
                ? SlotContent(icon: "star.fill", text: "configured")
                : SlotContent(icon: "square.dashed", text: "")
        }
        model.settings = settings

        let captured = try XCTUnwrap(model.addCapturedSlot(text: "hello\nworld", bundleID: nil))
        XCTAssertEqual(captured.presetName, model.globalPreset.localizedName)
        XCTAssertEqual(captured.slotIndex, 1)
        XCTAssertEqual(model.globalPreset.slots[1].text, "hello\nworld")
        XCTAssertEqual(model.globalPreset.slots[1].label, "hello")
        XCTAssertEqual(model.globalPreset.slots[1].icon, "text.bubble.fill")
        XCTAssertTrue(model.canUndo)

        model.undoPresetEdit()
        XCTAssertFalse(model.globalPreset.slots[1].isConfigured)

        // An existing app preset is preferred over the global preset.
        model.addAppPreset(bundleID: "com.example.editor", name: "Editor")
        let appCaptured = try XCTUnwrap(model.addCapturedSlot(text: "from app", bundleID: "com.example.editor"))
        XCTAssertEqual(appCaptured.presetName, "Editor")
        XCTAssertEqual(appCaptured.slotIndex, 1)
        XCTAssertEqual(model.settings.presets.last?.slots[1].text, "from app")

        // Flatten the preset tree for search and recent-resolution.
        var preset = AppPreset(name: "Search", slots: [
            SlotContent(icon: "star.fill", text: "Hello there", label: "Greeting"),
            SlotContent(
                icon: "folder.fill",
                text: "",
                label: "Work",
                folderItems: [
                    SlotContent(icon: "doc.fill", text: "Monthly report"),
                    SlotContent(
                        icon: "folder.fill",
                        text: "",
                        label: "Clients",
                        folderItems: [SlotContent(icon: "envelope.fill", text: "Invoice mail")]
                    )
                ],
                folderCapacity: 2,
                folderColumns: 2
            ),
            .empty
        ])
        let entries = SlotSearch.entries(in: preset)
        XCTAssertEqual(entries.map(\.path), [[0], [1, 0], [1, 1, 0]])
        XCTAssertEqual(entries.map(\.title), ["Greeting", "Monthly report", "Invoice mail"])
        XCTAssertTrue(entries[2].detail.contains("Work"))
        XCTAssertTrue(entries[2].detail.contains("Clients"))

        XCTAssertEqual(SlotSearch.filter(entries, query: "hello").map(\.path), [[0]])
        XCTAssertEqual(SlotSearch.filter(entries, query: "invoice").map(\.path), [[1, 1, 0]])
        XCTAssertEqual(SlotSearch.filter(entries, query: "work").map(\.path), [[1, 0], [1, 1, 0]])
        XCTAssertTrue(SlotSearch.filter(entries, query: "no-such-term").isEmpty)

        let recent = SlotSearch.resolveRecent(
            [
                RecentSlot(presetID: presetID, path: [1, 0]),
                RecentSlot(presetID: presetID, path: [9, 9]),
                RecentSlot(presetID: presetID, path: [0]),
                RecentSlot(presetID: presetID, path: [1, 0])
            ],
            entries: entries,
            limit: 6
        )
        XCTAssertEqual(recent.map(\.path), [[1, 0], [0]])
    }

    func testRecentPinAndRemoveKeepPinnedFirst() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-pin-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        let presetID = model.globalPresetID

        model.recordRecentUse(presetID: presetID, path: [0])
        model.recordRecentUse(presetID: presetID, path: [1])
        model.recordRecentUse(presetID: presetID, path: [2])
        XCTAssertEqual(model.settings.recentSlots.map(\.path), [[2], [1], [0]])

        model.togglePinnedRecent(presetID: presetID, path: [0])
        XCTAssertTrue(model.settings.recentSlots.first { $0.path == [0] }?.pinned ?? false)

        let entries = [0, 1, 2].map { index in
            SlotSearchEntry(
                path: [index],
                icon: "star",
                title: "t\(index)",
                detail: "",
                searchText: "t\(index)",
                pinyinFull: "t\(index)",
                pinyinInitials: "t"
            )
        }
        let resolved = SlotSearch.resolveRecent(model.settings.recentSlots, entries: entries)
        XCTAssertEqual(resolved.map(\.path), [[0], [2], [1]])
        XCTAssertEqual(resolved.first?.pinned, true)

        // Using a pinned slot keeps it pinned and moves it to the front.
        model.recordRecentUse(presetID: presetID, path: [0])
        XCTAssertEqual(model.settings.recentSlots.first?.path, [0])
        XCTAssertEqual(model.settings.recentSlots.first?.pinned, true)

        // A brand-new pin is stored and can be removed again.
        model.togglePinnedRecent(presetID: presetID, path: [5])
        XCTAssertTrue(model.settings.recentSlots.contains { $0.path == [5] && $0.pinned })
        model.removeRecent(presetID: presetID, path: [5])
        XCTAssertFalse(model.settings.recentSlots.contains { $0.path == [5] })

        model.togglePinnedRecent(presetID: presetID, path: [0])
        XCTAssertFalse(model.settings.recentSlots.first { $0.path == [0] }?.pinned ?? true)
    }

    func testMultiplePresetsPerAppAndCycleOrder() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-multi-preset-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)

        let firstID = model.addAppPreset(bundleID: "com.example.chat", name: "Chat")
        let secondID = model.addAppPreset(bundleID: "com.example.chat", name: "Chat")
        XCTAssertNotEqual(firstID, secondID)

        let chatPresets = model.settings.presets.filter { $0.bundleID == "com.example.chat" }
        XCTAssertEqual(chatPresets.count, 2)
        XCTAssertEqual(Set(chatPresets.map(\.name)).count, 2)
        XCTAssertEqual(chatPresets.last?.name, "Chat 2")
        XCTAssertEqual(model.presetForApp("com.example.chat").id, firstID)

        let available = model.presetsAvailable(for: "com.example.chat")
        XCTAssertEqual(available.map(\.id), [firstID, secondID, model.globalPresetID])
        XCTAssertEqual(model.presetsAvailable(for: "com.other.app").map(\.isGlobal), [true])
        XCTAssertEqual(model.presetsAvailable(for: nil).map(\.isGlobal), [true])
    }

    func testSearchMatchesPinyinFullAndInitials() {
        let preset = AppPreset(name: "Test", slots: [
            SlotContent(icon: "person.fill", text: "姓名：张三", label: "身份"),
            SlotContent(icon: "mappin", text: "北京市朝阳区", label: "地址"),
            SlotContent(icon: "star.fill", text: "谢谢", label: "感谢")
        ])
        let entries = SlotSearch.entries(in: preset)
        XCTAssertEqual(SlotSearch.filter(entries, query: "sf").map(\.title), ["身份"])
        XCTAssertEqual(SlotSearch.filter(entries, query: "shenfen").map(\.title), ["身份"])
        XCTAssertEqual(SlotSearch.filter(entries, query: "dz").map(\.title), ["地址"])
        XCTAssertEqual(SlotSearch.filter(entries, query: "ganxie").map(\.title), ["感谢"])
        XCTAssertEqual(SlotSearch.filter(entries, query: "zhang").map(\.title), ["身份"])
    }

    func testLegacyRecentSlotWithoutPinnedFieldDecodesAsUnpinned() throws {
        let id = UUID()
        let json = "{\"presetID\":\"\(id.uuidString)\",\"path\":[0,2]}"
        let recent = try JSONDecoder().decode(RecentSlot.self, from: Data(json.utf8))
        XCTAssertEqual(recent.presetID, id)
        XCTAssertEqual(recent.path, [0, 2])
        XCTAssertFalse(recent.pinned)
    }

    func testSlotShortcutCodingAndDirectMatching() throws {
        let legacy = try JSONDecoder().decode(
            SlotContent.self,
            from: Data(#"{"icon":"star.fill","text":"hi"}"#.utf8)
        )
        XCTAssertNil(legacy.shortcut)

        let commandShiftBracket = Shortcut(
            keyCode: 33,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue,
            keyLabel: "["
        )
        var slot = SlotContent(icon: "star.fill", text: "direct")
        slot.shortcut = commandShiftBracket
        let decoded = try JSONDecoder().decode(SlotContent.self, from: try JSONEncoder().encode(slot))
        XCTAssertEqual(decoded.shortcut, commandShiftBracket)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-shortcut-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        let presetID = model.globalPresetID
        var preset = model.globalPreset
        preset.slots[0] = SlotContent(
            icon: "star.fill",
            text: "root",
            shortcut: commandShiftBracket
        )
        preset.slots[1] = SlotContent(
            icon: "folder.fill",
            label: "Folder",
            folderItems: [
                SlotContent(
                    icon: "doc.fill",
                    text: "child",
                    shortcut: Shortcut(keyCode: 11, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "B")
                ),
                SlotContent(
                    icon: "folder.fill",
                    label: "Sub",
                    folderItems: [
                        SlotContent(
                            icon: "envelope.fill",
                            text: "grand",
                            shortcut: Shortcut(keyCode: 35, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "P")
                        )
                    ]
                )
            ]
        )
        // Folders themselves never carry a direct shortcut, even if data has one.
        preset.slots[2] = SlotContent(
            icon: "folder.fill",
            folderItems: [],
            shortcut: Shortcut(keyCode: 1, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "S")
        )
        // Label-only slot with a shortcut but no inserted text.
        preset.slots[3] = SlotContent(
            icon: "list.bullet",
            text: "",
            label: "清注释",
            shortcut: Shortcut(
                keyCode: 44,
                modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue,
                keyLabel: "?"
            )
        )
        let globalIndex = try XCTUnwrap(model.settings.presets.firstIndex(where: { $0.isGlobal }))
        model.settings.presets[globalIndex] = preset

        let shortcuts = model.directSlotShortcuts()
        XCTAssertEqual(shortcuts.map(\.path), [[0], [1, 0], [1, 1, 0], [3]])
        XCTAssertEqual(shortcuts.first?.presetID, presetID)

        let match = model.matchDirectSlotShortcut(
            keyCode: 33,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue
        )
        XCTAssertEqual(match?.path, [0])
        XCTAssertEqual(
            model.matchDirectSlotShortcut(keyCode: 35, modifiers: CGEventFlags.maskCommand.rawValue)?.path,
            [1, 1, 0]
        )
        // Missing Shift does not match.
        XCTAssertNil(model.matchDirectSlotShortcut(keyCode: 33, modifiers: CGEventFlags.maskCommand.rawValue))
        // Folder-level shortcuts are ignored.
        XCTAssertNil(model.matchDirectSlotShortcut(keyCode: 1, modifiers: CGEventFlags.maskCommand.rawValue))
        // A slot without inserted text does not consume its shortcut: the key
        // passes through to the app underneath (for example VS Code's own ⌘/).
        XCTAssertNil(model.matchDirectSlotShortcut(
            keyCode: 44,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue
        ))

        // The panel shortcut always wins over a slot shortcut using the same keys.
        model.settings.shortcut = commandShiftBracket
        XCTAssertNil(model.matchDirectSlotShortcut(
            keyCode: 33,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue
        ))
    }

    func testPresetAppearanceOverridesResolveClampAndRoundTrip() throws {
        let defaults = AppSettings()
        var appearance = PresetAppearance()
        appearance.shape = .rectangle
        appearance.rectSize = 4
        appearance.circleCount = 3
        appearance.slotColor = RGBA(hex: 0x112233)
        appearance.highlightColor = RGBA(hex: 0x445566)
        appearance.textColor = RGBA(hex: 0x778899)
        appearance.panelScale = 1.25
        appearance.folderScale = 0.8
        let preset = AppPreset(
            name: "Custom",
            slots: [SlotContent(icon: "star.fill", text: "x")],
            appearance: appearance
        )

        let resolved = defaults.resolved(for: preset)
        XCTAssertEqual(resolved.shape, .rectangle)
        XCTAssertEqual(resolved.rectSize, 4)
        XCTAssertEqual(resolved.circleCount, 3)
        XCTAssertEqual(resolved.slotColor, RGBA(hex: 0x112233))
        XCTAssertEqual(resolved.highlightColor, RGBA(hex: 0x445566))
        XCTAssertEqual(resolved.textColor, RGBA(hex: 0x778899))
        XCTAssertEqual(resolved.panelScale, 1.25)
        XCTAssertEqual(resolved.folderScale, 0.8)

        // Untouched fields keep following the global defaults.
        var partial = PresetAppearance()
        partial.panelScale = 0.7
        let partialResolved = defaults.resolved(for: AppPreset(name: "Partial", slots: [], appearance: partial))
        XCTAssertEqual(partialResolved.panelScale, 0.7)
        XCTAssertEqual(partialResolved.folderScale, defaults.folderScale)
        XCTAssertEqual(partialResolved.shape, defaults.shape)
        XCTAssertEqual(partialResolved.slotColor, defaults.slotColor)

        // Invalid imported overrides are clamped.
        var wild = PresetAppearance()
        wild.rectSize = 99
        wild.circleCount = -5
        wild.panelScale = 9
        wild.folderScale = 0.01
        let wildResolved = defaults.resolved(for: AppPreset(name: "Wild", slots: [], appearance: wild))
        XCTAssertEqual(wildResolved.rectSize, 4)
        XCTAssertEqual(wildResolved.circleCount, 0)
        XCTAssertEqual(wildResolved.panelScale, LayoutEngine.panelScaleRange.upperBound)
        XCTAssertEqual(wildResolved.folderScale, LayoutEngine.folderScaleRange.lowerBound)

        // A preset without overrides simply uses the global settings.
        let plain = AppPreset(name: "Plain", slots: [])
        XCTAssertEqual(defaults.resolved(for: plain).panelScale, defaults.panelScale)
        XCTAssertEqual(defaults.resolved(for: plain).shape, defaults.shape)
        XCTAssertEqual(defaults.resolved(for: nil).shape, defaults.shape)

        // Coding round-trip and old presets without the field.
        let decoded = try JSONDecoder().decode(AppPreset.self, from: try JSONEncoder().encode(preset))
        XCTAssertEqual(decoded.appearance, appearance)
        let legacy = try JSONDecoder().decode(AppPreset.self, from: try JSONEncoder().encode(plain))
        XCTAssertNil(legacy.appearance)

        // The model resolves the active preset's overrides and geometry.
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-appearance-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        var settings = model.settings
        let globalIndex = try XCTUnwrap(settings.presets.firstIndex(where: { $0.isGlobal }))
        settings.presets[globalIndex].appearance = appearance
        model.settings = settings
        model.activePreset = model.settings.presets[globalIndex]
        XCTAssertEqual(model.effectiveSettings.shape, .rectangle)
        XCTAssertEqual(model.effectiveSettings.panelScale, 1.25)
        XCTAssertEqual(LayoutEngine.geometry(for: model.effectiveSettings).slotCount, 16)
    }

    func testKeyActionCodingMatchingAndSearch() throws {
        let legacy = try JSONDecoder().decode(
            SlotContent.self,
            from: Data(#"{"icon":"list.bullet","label":"切换注释"}"#.utf8)
        )
        XCTAssertNil(legacy.action)
        XCTAssertFalse(legacy.isAction)

        let commandSlash = Shortcut(keyCode: 44, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "/")
        let chordK = Shortcut(keyCode: 40, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "K")
        let chordC = Shortcut(keyCode: 8, modifiers: CGEventFlags.maskCommand.rawValue, keyLabel: "C")

        var toggleComment = SlotContent(icon: "switch.2", text: "", label: "切换注释")
        toggleComment.action = KeyAction(steps: [commandSlash])
        toggleComment.shortcut = Shortcut(
            keyCode: 33,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue,
            keyLabel: "["
        )
        XCTAssertTrue(toggleComment.isAction)
        XCTAssertTrue(toggleComment.isConfigured)
        XCTAssertEqual(toggleComment.action?.displayString, "⌘/")

        let decoded = try JSONDecoder().decode(SlotContent.self, from: try JSONEncoder().encode(toggleComment))
        XCTAssertEqual(decoded.action, KeyAction(steps: [commandSlash]))
        XCTAssertEqual(decoded.shortcut, toggleComment.shortcut)

        var chordAction = SlotContent(icon: "list.bullet", text: "", label: "组合命令")
        chordAction.action = KeyAction(steps: [chordK, chordC])
        chordAction.shortcut = Shortcut(
            keyCode: 30,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskAlternate.rawValue,
            keyLabel: "]"
        )
        XCTAssertEqual(chordAction.action?.displayString, "⌘K → ⌘C")

        var emptyAction = SlotContent(icon: "square.dashed", text: "", label: "未录制")
        emptyAction.action = KeyAction(steps: [])
        emptyAction.shortcut = Shortcut(
            keyCode: 21,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue,
            keyLabel: "4"
        )
        XCTAssertTrue(emptyAction.isAction)
        XCTAssertTrue(emptyAction.isConfigured)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-key-action-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let model = AppModel(storeURL: url)
        var preset = model.globalPreset
        preset.slots[0] = toggleComment
        preset.slots[1] = chordAction
        preset.slots[2] = emptyAction
        let globalIndex = try XCTUnwrap(model.settings.presets.firstIndex(where: { $0.isGlobal }))
        model.settings.presets[globalIndex] = preset

        // Action slots consume their slot shortcut and are dispatched by path.
        XCTAssertEqual(
            model.matchDirectSlotShortcut(
                keyCode: 33,
                modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue
            )?.path,
            [0]
        )
        XCTAssertEqual(
            model.matchDirectSlotShortcut(
                keyCode: 30,
                modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskAlternate.rawValue
            )?.path,
            [1]
        )
        // An action with no steps yet must not swallow the shortcut.
        XCTAssertNil(
            model.matchDirectSlotShortcut(
                keyCode: 21,
                modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue
            )
        )

        // Search shows action slots by label and by their key sequence.
        let searchPreset = AppPreset(name: "Actions", slots: [
            toggleComment,
            SlotContent(icon: "star.fill", text: "hello")
        ])
        let entries = SlotSearch.entries(in: searchPreset)
        XCTAssertEqual(entries.map(\.title), ["切换注释", "hello"])
        XCTAssertTrue(entries[0].detail.contains("⌘/"))
        XCTAssertEqual(SlotSearch.filter(entries, query: "切换").map(\.path), [[0]])
    }

    func testNormalizeReplacesShiftedShortcutLabels() throws {
        var settings = AppSettings()
        let shiftedSlash = Shortcut(
            keyCode: 44,
            modifiers: CGEventFlags.maskCommand.rawValue | CGEventFlags.maskShift.rawValue,
            keyLabel: "?"
        )
        settings.shortcut = shiftedSlash
        settings.presets[0].slots[0].shortcut = shiftedSlash
        settings.presets[0].slots[0].action = KeyAction(steps: [shiftedSlash])

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slot-label-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONEncoder().encode(settings).write(to: url)

        let model = AppModel(storeURL: url)
        let resolvedLabel = try XCTUnwrap(KeyLabelResolver.label(forKeyCode: 44))
        XCTAssertNotEqual(resolvedLabel, "?")
        XCTAssertEqual(model.settings.shortcut.keyLabel, resolvedLabel)
        XCTAssertEqual(model.globalPreset.slots[0].shortcut?.keyLabel, resolvedLabel)
        XCTAssertEqual(model.globalPreset.slots[0].action?.steps.first?.keyLabel, resolvedLabel)
    }
}
