import UIKit
import XCTest

final class AquariumUITests: XCTestCase {
    @MainActor
    private func capture(_ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func tap(_ identifier: String, in app: XCUIApplication) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 8), "Missing \(identifier)")
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 4))
        button.tap()
    }

    @MainActor
    func testAquariumDecoratingAndWidgetPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout: 12))
        capture(app)

        let fit = app.buttons["fitTank"]
        XCTAssertEqual(fit.value as? String, "100%")
        tap("zoomIn", in: app)
        XCTAssertEqual(fit.value as? String, "125%")
        let surface = app.descendants(matching: .any)["tankSurface"]
        XCTAssertTrue(surface.waitForExistence(timeout: 3))
        surface.pinch(withScale: 1.6, velocity: 2)
        let zoomed = Int((fit.value as? String ?? "").dropLast()) ?? 0
        XCTAssertGreaterThan(zoomed, 125)
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76))
        let end = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.39))
        start.press(forDuration: 0.1, thenDragTo: end)
        capture(app)
        tap("fitTank", in: app)
        XCTAssertEqual(fit.value as? String, "100%")
        tap("zoomOut", in: app)
        XCTAssertEqual(fit.value as? String, "75%")
        capture(app)
        tap("fitTank", in: app)
        tap("decorate", in: app)
        XCTAssertTrue(app.buttons["doneDecorating"].waitForExistence(timeout: 5))
        capture(app)
        tap("select-rock", in: app)
        app.sliders["Height"].adjust(toNormalizedSliderPosition: 0.59)
        capture(app)
        tap("cancelDecorating", in: app)
        tap("decorate", in: app)
        tap("doneDecorating", in: app)
        XCTAssertTrue(app.buttons["doneDecorating"].waitForNonExistence(timeout: 5))

        tap("widgetPreview", in: app)
        let label = NSPredicate(format: "label == %@ OR label BEGINSWITH %@", "Home Screen", "Aquarium with ")
        let preview = app.descendants(matching: .any).matching(label).firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 8))
        capture(app)
        app.segmentedControls.buttons["Camera 2"].tap()
        app.segmentedControls.buttons["Small"].tap()
        capture(app)
        app.segmentedControls.buttons["Through glass"].tap()
        XCTAssertTrue(app.sliders["Zoom"].waitForExistence(timeout: 3))
        app.sliders["Zoom"].adjust(toNormalizedSliderPosition: 0.25)
        capture(app)
    }

    @MainActor
    func testDressingRoom() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let avatar = app.buttons["wardrobe"]
        tap("wardrobe",in:app)
        let save = app.buttons["saveLook"]
        XCTAssertTrue(save.waitForExistence(timeout:5))
        XCTAssertFalse(save.isEnabled)
        capture(app)
        tap("look-fins",in:app)
        tap("dye-chestnut",in:app)
        app.segmentedControls.buttons["Hair"].tap()
        tap("look-braid",in:app)
        tap("dye-lilac",in:app)
        capture(app)
        app.segmentedControls.buttons["Outfit"].tap()
        tap("look-slicker",in:app)
        tap("dye-indigo",in:app)
        tap("undoLook",in:app)
        tap("compareLook",in:app)
        XCTAssertFalse(save.isEnabled)
        tap("compareLook",in:app)
        capture(app)
        tap("saveLook",in:app)
        XCTAssertTrue(avatar.waitForExistence(timeout:6))
        let expected = "Finfolk, Chestnut, Lilac Kelp Braid, Gold Rain Slicker"
        XCTAssertEqual(avatar.value as? String, expected)
        capture(app)
        app.terminate()
        app.launch()
        XCTAssertTrue(avatar.waitForExistence(timeout:8))
        XCTAssertEqual(avatar.value as? String, expected)
        tap("wardrobe",in:app)
        tap("look-human",in:app)
        tap("cancelLook",in:app)
        XCTAssertTrue(avatar.waitForExistence(timeout:6))
        XCTAssertEqual(avatar.value as? String, expected)
        tap("widgetPreview",in:app)
        XCTAssertTrue(app.segmentedControls.buttons["Medium"].waitForExistence(timeout:6))
        let preview = app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "Aquarium with Pip")).firstMatch
        for size in ["Medium","Small","Large"] {
            if size != "Medium" { app.segmentedControls.buttons[size].tap() }
            XCTAssertTrue(preview.waitForExistence(timeout:4))
            XCTAssertEqual(preview.value as? String, expected)
            capture(app)
        }
        app.segmentedControls.buttons["Camera 2"].tap()
        capture(app)
    }

    @MainActor
    func testObjectCollection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate",in:app)
        tap("objectCatalog",in:app)
        XCTAssertTrue(app.buttons["addObject-duck"].waitForExistence(timeout:5))
        capture(app)
        tap("addObject-duck",in:app)
        for id in ["lamp","bed","plant"] {
            tap("objectCatalog",in:app)
            tap("addObject-"+id,in:app)
        }
        capture(app)
        tap("doneDecorating",in:app)
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout:5))
        capture(app)
        app.terminate()
        app.launch()
        tap("decorate",in:app)
        for id in ["duck","lamp","bed","plant"] {
            XCTAssertTrue(app.buttons["select-"+id].exists)
        }
        tap("objectCatalog",in:app)
        tap("addObject-lamp",in:app)
        tap("putAway",in:app)
        XCTAssertFalse(app.buttons["select-lamp"].exists)
        tap("cancelDecorating",in:app)
        tap("widgetPreview",in:app)
        XCTAssertTrue(app.segmentedControls.buttons["Medium"].waitForExistence(timeout:6))
        capture(app)
        app.segmentedControls.buttons["Camera 2"].tap()
        app.segmentedControls.buttons["Large"].tap()
        capture(app)
    }

    @MainActor
    func testIsometricFurniture() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {
            "bookshelf":{"x":-0.23,"depth":0.29,"height":0},
            "desk":{"x":-0.52,"depth":0.61,"height":0},
            "bed":{"x":0.39,"depth":0.56,"height":0},
            "lamp":{"x":0.21,"depth":0.24,"height":0},
            "seaweed":{"x":0.02,"depth":0.12,"height":0},
            "carpet":{"x":0.03,"depth":0.92,"height":0},
            "beanbag":{"x":-0.29,"depth":0.92,"height":0},
            "rock":{"x":-0.06,"depth":1.30,"height":0},
            "fountain":{"x":0.26,"depth":1.04,"height":0}
        }
        """
        app.launch()
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout:8))
        capture(app)
        tap("decorate",in:app)
        tap("objectCatalog",in:app)
        XCTAssertTrue(app.buttons["addObject-bed"].waitForExistence(timeout:4))
        capture(app)
        tap("addObject-bed",in:app)
        tap("turnObject",in:app)
        capture(app)
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        tap("widgetPreview",in:app)
        app.segmentedControls.buttons["Camera 2"].tap()
        app.segmentedControls.buttons["Large"].tap()
        capture(app)
    }

    // Compare the outer faces, away from Pip's starting position and the toolbar.
    // Require a broad color change so a few animated bubbles can't pass the test.
    @MainActor
    private func wallPixels(_ surface: XCUIElement) throws -> [UInt8] {
        let image = try XCTUnwrap(surface.screenshot().image.cgImage)
        var pixels = [UInt8](repeating: 0, count: 100 * 100 * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: 100, height: 100,
                bitsPerComponent: 8, bytesPerRow: 400, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        return pixels
    }

    // Two 8 × 8 levels should have a single straight silhouette across the join.
    // Compare with the tank's own width so this also works on narrower screens.
    @MainActor
    private func assertFullWidthJoin(_ surface: XCUIElement, rows: ClosedRange<Int>) throws {
        let pixels = try wallPixels(surface)
        func width(_ y: Int) -> Int {
            let water = (0..<100).filter { x in
                let i = (100 * y + x) * 4
                let r = pixels[i], g = pixels[i+1], b = pixels[i+2]
                return max(r,g,b) - min(r,g,b) > 48
            }
            guard let left = water.first, let right = water.last else { return 0 }
            return right - left + 1
        }
        let widest = (30...70).map { width($0) }.max() ?? 0
        XCTAssertGreaterThan(widest, 0, "No tank detected")
        // Allow isolated highlights but reject a sustained gap or narrow tube.
        let narrow = rows.filter { width($0) * 5 < widest * 4 }
        XCTAssertLessThanOrEqual(narrow.count, 2, "Stack narrows at rows \(narrow)")
    }

    @MainActor
    func testTallTank() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        tap("addAbove", in: app)
        XCTAssertTrue(app.staticTexts["8 × 8 room"].waitForExistence(timeout: 4))
        tap("attachRoom", in: app)
        tap("doneDecorating", in: app)
        let glass = app.buttons["frontGlass"]
        XCTAssertTrue(glass.waitForExistence(timeout: 4))
        XCTAssertEqual(glass.value as? String, "Off")
        let surface = app.descendants(matching: .any)["tankSurface"]
        capture(app)
        try assertFullWidthJoin(surface, rows: 40...60)
        tap("frontGlass", in: app)
        XCTAssertEqual(glass.value as? String, "On")
        capture(app)
        try assertFullWidthJoin(surface, rows: 40...60)

        // Reopen on home. The upper placement plane still accepts taps even
        // though no physical floor separates the two volumes of water.
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.staticTexts["Level 0"].waitForExistence(timeout: 4))
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48)).tap()
        XCTAssertTrue(app.staticTexts["Level 1"].waitForExistence(timeout: 4))
        tap("removeSection", in: app)
        XCTAssertTrue(app.staticTexts["Level 0"].waitForExistence(timeout: 4))
        tap("undoSection", in: app)
        XCTAssertTrue(app.staticTexts["Level 1"].waitForExistence(timeout: 4))
    }

    @MainActor
    func testOverhang() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        tap("addAbove", in: app)
        let size = app.sliders["Size"]
        XCTAssertTrue(size.waitForExistence(timeout: 4))
        size.adjust(toNormalizedSliderPosition: 1)
        let upper = app.staticTexts["12 × 12 room"]
        XCTAssertTrue(upper.waitForExistence(timeout: 4))
        tap("attachRoom", in: app)
        tap("doneDecorating", in: app)
        let glass = app.buttons["frontGlass"]
        XCTAssertTrue(glass.waitForExistence(timeout: 4))
        XCTAssertEqual(glass.value as? String, "Off")
        capture(app)
        tap("frontGlass", in: app)
        XCTAssertEqual(glass.value as? String, "On")
        capture(app)

        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.staticTexts["Level 0"].waitForExistence(timeout: 4))
        let surface = app.descendants(matching: .any)["tankSurface"]
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48)).tap()
        XCTAssertTrue(app.staticTexts["Level 1"].waitForExistence(timeout: 4))
        XCTAssertTrue(upper.exists)
        XCTAssertTrue(app.buttons["removeSection"].isEnabled)
    }

    @MainActor
    func testVerticalRooms() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let glass = app.buttons["frontGlass"]
        XCTAssertTrue(glass.waitForExistence(timeout: 8))
        XCTAssertEqual(glass.value as? String, "Off")
        let surface = app.descendants(matching: .any)["tankSurface"]
        let off = try wallPixels(surface)
        capture(app)
        tap("frontGlass", in: app)
        XCTAssertEqual(glass.value as? String, "On")
        capture(app)
        let on = try wallPixels(surface)
        for (face, columns) in [("left", 10..<30), ("right", 70..<90)] {
            var changed = 0
            for y in 48..<56 {
                for x in columns {
                    let i = (100 * y + x) * 4
                    if (i..<i+3).contains(where: { abs(Int(on[$0]) - Int(off[$0])) >= 10 }) {
                        changed += 1
                    }
                }
            }
            XCTAssertGreaterThan(changed, 56, "Front glass barely changed the \(face) wall")
        }

        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.staticTexts["Level 0"].waitForExistence(timeout: 4))
        tap("addAbove", in: app)
        XCTAssertTrue(app.staticTexts["Level 1"].waitForExistence(timeout: 4))
        let size = app.sliders["Size"]
        let originalSize = size.value as? String
        size.adjust(toNormalizedSliderPosition: 0.33)
        XCTAssertNotEqual(size.value as? String, originalSize)
        capture(app)
        tap("attachRoom", in: app)
        XCTAssertTrue(app.buttons["addBelow"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["addBelow"].isEnabled)
        tap("doneDecorating", in: app)

        // Reopen on the original floor, with the upper footprint occupied.
        app.terminate()
        app.launch()
        XCTAssertTrue(glass.waitForExistence(timeout: 8))
        XCTAssertEqual(glass.value as? String, "On")
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["addAbove"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["addAbove"].isEnabled)
        tap("addBelow", in: app)
        XCTAssertTrue(app.staticTexts["Level -1"].waitForExistence(timeout: 4))
        capture(app)
        tap("attachRoom", in: app)
        tap("doneDecorating", in: app)
        XCTAssertTrue(glass.waitForExistence(timeout: 4))
        XCTAssertEqual(glass.value as? String, "On")
        capture(app)

        tap("widgetPreview", in: app)
        let controls = app.segmentedControls.buttons
        XCTAssertTrue(controls["Camera 2"].waitForExistence(timeout: 6))
        capture(app)
        controls["Camera 2"].tap()
        XCTAssertTrue(controls["Whole tank"].isSelected)
        controls["Large"].tap()
        XCTAssertTrue(controls["Large"].isSelected)
        capture(app)
        tap("Cancel", in: app)
        XCTAssertTrue(glass.waitForExistence(timeout: 4))
        XCTAssertEqual(glass.value as? String, "On")
        tap("frontGlass", in: app)
        XCTAssertEqual(glass.value as? String, "Off")
        capture(app)

        // The top level is smaller, but the bottom two must meet at full width.
        try assertFullWidthJoin(surface, rows: 52...72)

        app.terminate()
        app.launch()
        XCTAssertTrue(glass.waitForExistence(timeout: 8))
        XCTAssertEqual(glass.value as? String, "Off")
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["addAbove"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["addAbove"].isEnabled)
        XCTAssertFalse(app.buttons["addBelow"].isEnabled)
    }

    @MainActor
    func testGlassSteps() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        // Five equal rooms with three rightmost tips at the same screen x.
        for edge in [2, 1, 2, 1] {
            tap("edge-\(edge)", in: app)
            XCTAssertTrue(app.staticTexts["8 × 8 room"].waitForExistence(timeout: 4))
            tap("attachRoom", in: app)
        }
        tap("doneDecorating", in: app)
        let fit = app.buttons["fitTank"]
        XCTAssertTrue(fit.waitForExistence(timeout: 5))
        XCTAssertEqual(fit.value as? String, "100%")
        capture(app)
        tap("frontGlass", in: app)
        XCTAssertEqual(app.buttons["frontGlass"].value as? String, "On")
        capture(app)
        tap("frontGlass", in: app)
        XCTAssertEqual(app.buttons["frontGlass"].value as? String, "Off")

        tap("zoomIn", in: app)
        XCTAssertEqual(fit.value as? String, "125%")
        let surface = app.descendants(matching: .any)["tankSurface"]
        let start = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        let end = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end)
        capture(app)

        // The widget reads the saved layout independently of tank zoom and pan.
        app.terminate()
        app.launch()
        tap("widgetPreview", in: app)
        let controls = app.segmentedControls.buttons
        XCTAssertTrue(controls["Camera 1"].waitForExistence(timeout: 6))
        for (camera, mode) in [("Camera 1", "Through glass"), ("Camera 2", "Whole tank")] {
            if !controls[camera].isSelected { controls[camera].tap() }
            XCTAssertTrue(controls[mode].isSelected)
            for size in ["Small", "Medium", "Large"] {
                controls[size].tap()
                XCTAssertTrue(controls[size].isSelected)
                capture(app)
            }
        }
    }

    @MainActor
    func testExpansion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        capture(app)
        tap("edge-1",in:app)
        let slider = app.sliders["Size"]
        XCTAssertTrue(slider.waitForExistence(timeout:4))
        slider.adjust(toNormalizedSliderPosition:0.12)
        app.sliders["Slide"].adjust(toNormalizedSliderPosition:0.74)
        capture(app)
        tap("attachRoom",in:app)
        tap("edge-1",in:app)
        tap("attachRoom",in:app)
        tap("edge-2",in:app)
        slider.adjust(toNormalizedSliderPosition:0.58)
        tap("attachRoom",in:app)
        capture(app)
        tap("removeSection", in: app)
        tap("undoSection", in: app)
        app.segmentedControls.buttons["Objects"].tap()
        let surface = app.descendants(matching: .any)["tankSurface"]
        surface.coordinate(withNormalizedOffset:CGVector(dx:0.53,dy:0.69)).tap()
        tap("select-rock", in: app)
        surface.coordinate(withNormalizedOffset:CGVector(dx:0.15,dy:0.79)).tap()
        capture(app)
        tap("doneDecorating", in: app)
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout: 5))
        capture(app)
        tap("widgetPreview", in: app)
        app.segmentedControls.buttons["Camera 2"].tap()
        capture(app)
        app.terminate()
        app.launch()
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        tap("edge-3",in:app)
        tap("cancelRoom",in:app)
        tap("cancelDecorating",in:app)
        tap("decorate",in:app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["edge-3"].waitForExistence(timeout:4))
    }

    @MainActor
    func testLayoutSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        tap("select-fountain", in: app)
        let slider = app.sliders["Height"]
        let initial = slider.value as? String
        slider.adjust(toNormalizedSliderPosition: 0.55)
        let raised = slider.value as? String
        XCTAssertNotNil(raised)
        XCTAssertNotEqual(initial, raised)
        tap("doneDecorating", in: app)
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        tap("decorate", in: app)
        tap("select-fountain", in: app)
        XCTAssertEqual(slider.value as? String, raised)
        tap("Floor", in: app)
        XCTAssertEqual(slider.value as? String, initial)
        tap("cancelDecorating", in: app)
        tap("decorate", in: app)
        XCTAssertEqual(slider.value as? String, raised)
    }
}
