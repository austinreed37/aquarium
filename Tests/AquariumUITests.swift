import UIKit
import XCTest

final class AquariumUITests: XCTestCase {
    @MainActor
    func testLocalFriendVisit() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("friends",in:app)
        tap("sampleVisit",in:app)
        XCTAssertTrue(app.descendants(matching:.any)["visitSurface"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["decorate"].exists)
        let jump = app.descendants(matching:.any)["visitJump"].firstMatch
        jump.press(forDuration:0.6)
        capture(app)
        tap("visitHome",in:app)
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["visitHome"].exists)
        capture(app)
    }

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
        XCTAssertFalse(app.sliders["Height"].exists)
        app.segmentedControls.buttons["Floors"].tap()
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
    func testRestoreFinn() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let avatar = app.buttons["wardrobe"]
        let finn = "Finfolk, Porcelain, Teal Finn Hood, Teal Tide Suit"
        tap("wardrobe",in:app)
        XCTAssertFalse(app.buttons["useFinn"].isEnabled)
        capture(app)
        tap("dye-peach",in:app)
        app.segmentedControls.buttons["Hair"].tap()
        tap("dye-pearl",in:app)
        tap("saveLook",in:app)
        XCTAssertTrue(avatar.waitForExistence(timeout:6))
        XCTAssertEqual(avatar.value as? String,"Finfolk, Peach, Pearl Finn Hood, Teal Tide Suit")
        app.terminate()
        app.launch()
        tap("wardrobe",in:app)
        tap("useFinn",in:app)
        XCTAssertEqual(app.images["previewLook"].label,finn)
        tap("undoLook",in:app)
        XCTAssertFalse(app.buttons["saveLook"].isEnabled)
        tap("useFinn",in:app)
        tap("saveLook",in:app)
        XCTAssertTrue(avatar.waitForExistence(timeout:6))
        app.terminate()
        app.launch()
        XCTAssertTrue(avatar.waitForExistence(timeout:8))
        XCTAssertEqual(avatar.value as? String,finn)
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
        tap("look-human",in:app)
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
    func testOverlappingLayers() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {
            "seaweed":{"x":0,"depth":0.87,"height":0},
            "rock":{"x":0,"depth":0.92,"height":0}
        }
        """
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let layer = app.buttons["objectLayer"]
        func change(_ action: String, to value: String) {
            tap("objectLayer",in:app)
            tap(action,in:app)
            XCTAssertEqual(layer.value as? String,value)
        }
        tap("decorate",in:app)
        XCTAssertEqual(layer.value as? String,"Automatic")
        change("Send to Back",to:"Back")
        let behind = try wallPixels(surface)
        capture(app)
        change("Bring to Front",to:"Front")
        let ahead = try wallPixels(surface)
        capture(app)
        // Choosing a layer must visibly change the overlap even while the
        // same object remains selected. Exclude the toolbar from comparison.
        let changed = behind.indices.filter {
            let x = ($0/4)%100, y = $0/400
            return (42...58).contains(x) && (56...80).contains(y) &&
                abs(Int(behind[$0])-Int(ahead[$0])) > 35
        }
        XCTAssertGreaterThan(changed.count,30)
        tap("cancelDecorating",in:app)
        tap("decorate",in:app)
        XCTAssertEqual(layer.value as? String,"Automatic")
        change("Send to Back",to:"Back")
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        tap("decorate",in:app)
        tap("select-rock",in:app)
        tap("select-seaweed",in:app)
        XCTAssertEqual(layer.value as? String,"Back")
        change("Automatic",to:"Automatic")
        tap("doneDecorating",in:app)
    }

    @MainActor
    func testCoastalViews() throws {
        continueAfterFailure = false
        let scenes: [[String:(Double,Double)]] = [
            ["armchair":(0.27,0.54),"tv":(-0.27,0.54),"nightstand":(-0.43,0.87),
             "stool":(0.10,0.71),"table":(0.02,1.12)],
            ["nook":(-0.31,0.54),"tub":(0.26,0.67),"hamper":(-0.36,0.97),
             "rug":(0.06,1.12),"duck":(0.12,0.84),"lamp":(-0.1,0.63)]
        ]
        for scene in scenes {
            for direction in [1.0,-1.0] {
                let app = XCUIApplication()
                app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
                var layout = scene
                layout["seaweed"] = (0.0,0.18)
                layout["fountain"] = (0.46,0.88)
                layout["rock"] = (-0.17,1.21)
                let points = layout.mapValues { ["x":$0.0*direction,"depth":$0.1,"height":0.0] }
                let data = try JSONSerialization.data(withJSONObject:points)
                app.launchEnvironment["AquariumTestLayout"] = String(decoding:data,as:UTF8.self)
                app.launch()
                XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout:10))
                capture(app)
                tap("widgetPreview",in:app)
                XCTAssertTrue(app.segmentedControls.buttons["Large"].waitForExistence(timeout:6))
                app.segmentedControls.buttons["Large"].tap()
                capture(app)
                app.segmentedControls.buttons["Camera 2"].tap()
                capture(app)
                app.terminate()
            }
        }
    }

    @MainActor
    func testCoastalFurniture() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {
            "armchair":{"x":0.23,"depth":0.54,"height":0},
            "tv":{"x":-0.25,"depth":0.56,"height":0},
            "stool":{"x":0.08,"depth":0.69,"height":0},
            "nightstand":{"x":-0.40,"depth":0.84,"height":0},
            "table":{"x":0.05,"depth":1.12,"height":0},
            "seaweed":{"x":0.0,"depth":0.15,"height":0},
            "rock":{"x":-0.18,"depth":1.18,"height":0},
            "fountain":{"x":0.42,"depth":0.83,"height":0}
        }
        """
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        XCTAssertTrue(surface.waitForExistence(timeout:10))
        grid(surface,1.68,4.38,height:0.14).tap()
        let sitting = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@", "Sitting"),object:surface)
        XCTAssertEqual(XCTWaiter.wait(for:[sitting],timeout:10),.completed)
        Thread.sleep(forTimeInterval:0.45)
        capture(app)
        tap("decorate",in:app)
        let tray = app.scrollViews.containing(.button,identifier:"select-nightstand").firstMatch
        if !app.buttons["select-nightstand"].isHittable { tray.swipeLeft() }
        tap("select-nightstand",in:app)
        tap("objectContents",in:app)
        for (id,item) in [("displaySlot-0","duck"),("displaySlot-1","lamp"),("storeInDrawer","oyster")] {
            tap(id,in:app)
            tap("attach-"+item,in:app)
        }
        XCTAssertTrue(app.buttons["return-oyster"].waitForExistence(timeout:5))
        capture(app)
        tap("closeContents",in:app)
        XCTAssertFalse(app.buttons["putAway"].isEnabled)
        tap("turnObject",in:app)
        tap("doneDecorating",in:app)
        XCTAssertTrue(app.buttons["decorate"].waitForExistence(timeout:5))
        app.terminate()
        app.launch()
        tap("widgetPreview",in:app)
        XCTAssertTrue(app.segmentedControls.buttons["Medium"].waitForExistence(timeout:6))
        capture(app)
        app.segmentedControls.buttons["Camera 2"].tap()
        app.segmentedControls.buttons["Large"].tap()
        capture(app)
        app.terminate()
        app.launch()
        tap("decorate",in:app)
        if !app.buttons["select-nightstand"].isHittable { tray.swipeLeft() }
        tap("select-nightstand",in:app)
        tap("objectContents",in:app)
        for id in ["oyster","duck","lamp"] { tap("return-"+id,in:app) }
        tap("closeContents",in:app)
        tap("putAway",in:app)
        XCTAssertFalse(app.buttons["select-nightstand"].exists)
    }

    @MainActor
    func testFurnitureVisits() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {
          "bed":{"x":0.36,"depth":0.69,"height":0},
          "couch":{"x":-0.34,"depth":0.65,"height":0},
          "lamp":{"x":0.02,"depth":1.27,"height":0},
          "seaweed":{"x":-0.10,"depth":0.26,"height":0},
          "rock":{"x":-0.26,"depth":1.13,"height":0},
          "fountain":{"x":0.16,"depth":0.31,"height":0}
        }
        """
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        XCTAssertTrue(surface.waitForExistence(timeout:10))
        func visit(_ u: Double, _ v: Double, height: Double, state: String) {
            grid(surface,u,v,height:height).tap()
            let goal = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@",state),object:surface)
            XCTAssertEqual(XCTWaiter.wait(for:[goal],timeout:9),.completed)
            Thread.sleep(forTimeInterval:0.32)
            capture(app)
        }
        visit(5.7,1.8,height:0.12,state:"Sleeping")
        visit(1.7,5.35,height:0.12,state:"Sitting")
        visit(6.97,6.76,height:0.16,state:"Reaching")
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
        let brush = app.buttons["brush"]
        XCTAssertTrue(brush.waitForExistence(timeout: 4))
        let surface = app.descendants(matching: .any)["tankSurface"]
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
        let brush = app.buttons["brush"]
        XCTAssertTrue(brush.waitForExistence(timeout: 4))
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
        let brush = app.buttons["brush"]
        XCTAssertTrue(brush.waitForExistence(timeout: 8))
        let surface = app.descendants(matching: .any)["tankSurface"]
        XCTAssertFalse(app.buttons["frontGlass"].exists)
        capture(app)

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
        XCTAssertTrue(brush.waitForExistence(timeout: 8))
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["addAbove"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["addAbove"].isEnabled)
        tap("addBelow", in: app)
        XCTAssertTrue(app.staticTexts["Level -1"].waitForExistence(timeout: 4))
        capture(app)
        tap("attachRoom", in: app)
        tap("doneDecorating", in: app)
        XCTAssertTrue(brush.waitForExistence(timeout: 4))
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
        XCTAssertTrue(brush.waitForExistence(timeout: 4))
        capture(app)

        // The top level is smaller, but the bottom two must meet at full width.
        try assertFullWidthJoin(surface, rows: 52...72)

        app.terminate()
        app.launch()
        XCTAssertTrue(brush.waitForExistence(timeout: 8))
        tap("decorate", in: app)
        app.segmentedControls.buttons["Expand"].tap()
        XCTAssertTrue(app.buttons["addAbove"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["addAbove"].isEnabled)
        XCTAssertFalse(app.buttons["addBelow"].isEnabled)
    }

    @MainActor
    func testGlassOpacity() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let slider = app.sliders["glassOpacity"]
        let value = app.staticTexts["glassValue"]
        let choices = app.segmentedControls.buttons
        tap("zoomIn",in:app)
        tap("glassSettings",in:app)
        XCTAssertTrue(slider.waitForExistence(timeout:5))
        XCTAssertEqual(value.label,"15%")
        choices["Back"].tap()
        XCTAssertEqual(value.label,"55%")
        slider.adjust(toNormalizedSliderPosition:0)
        let clear = try wallPixels(surface)
        slider.adjust(toNormalizedSliderPosition:1)
        let tinted = try wallPixels(surface)
        // The upper half of the tank changes even before tapping Done.
        let changes = (25..<48).reduce(0) { total,y in
            total + (20..<80).filter { x in
                let i = (100*y+x)*4
                return Int(clear[i])-Int(tinted[i]) > 25
            }.count
        }
        XCTAssertGreaterThan(changes,100)
        capture(app)
        tap("cancelGlass",in:app)
        XCTAssertEqual(app.buttons["fitTank"].value as? String,"125%")
        tap("glassSettings",in:app)
        var saved = [String:String]()
        for (name,initial,position) in [("Back","55%",0.74),("Floors","34%",0.63),
                                        ("Ceiling","12%",0.28),("Front","15%",0.08)] {
            choices[name].tap()
            XCTAssertEqual(value.label,initial)
            slider.adjust(toNormalizedSliderPosition:position)
            saved[name] = value.label
            XCTAssertNotEqual(value.label,initial)
        }
        tap("doneGlass",in:app)
        XCTAssertEqual(app.buttons["fitTank"].value as? String,"125%")
        app.terminate()
        app.launch()
        tap("glassSettings",in:app)
        for name in ["Back","Floors","Ceiling","Front"] {
            choices[name].tap()
            XCTAssertEqual(value.label,saved[name])
        }
        tap("resetGlass",in:app)
        XCTAssertEqual(value.label,"15%")
        choices["Back"].tap()
        XCTAssertEqual(value.label,"55%")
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

    /// The starter tank spans 1.48 × 1.70 world units. Aim at tile interiors
    /// in the fitted view, accounting for the space used by the current tray.
    @MainActor
    private func grid(_ surface: XCUIElement, _ u: Double, _ v: Double, height: Double = 0,
                      stackedLevel: Int? = nil) -> XCUICoordinate {
        let size = surface.frame.size
        let padding = 0.09 * min(size.width,size.height)
        let scale = min((size.width-padding)/1.48,(size.height-padding)/(stackedLevel == nil ? 1.70 : 2.50))
        let shift = stackedLevel.map { 0.4-Double($0)*0.8 } ?? 0
        let x = (u-v)*0.0925*scale
        let y = ((u+v)*0.04625-0.01-height*0.8+shift)*scale
        return surface.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
            .withOffset(CGVector(dx:x,dy:y))
    }

    @MainActor
    func testTapWalkAndPan() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        XCTAssertTrue(surface.waitForExistence(timeout:10))
        func expect(_ value: String, within timeout: Double = 5) {
            // A step can last less than the default predicate polling period.
            let end = Date().addingTimeInterval(timeout)
            while Date() < end {
                if surface.value as? String == value { return }
                Thread.sleep(forTimeInterval:0.06)
            }
            XCTFail("Expected \(value), found \(String(describing:surface.value))")
        }
        capture(app)
        grid(surface,7.3,2.6).tap()
        expect("Walking")
        capture(app)
        expect("Standing")
        capture(app)
        grid(surface,2.6,7.3).tap()
        expect("Stepping up")
        // Capture the top of the rock, after the first foot lifts.
        Thread.sleep(forTimeInterval:0.23)
        capture(app)
        expect("Standing")
        capture(app)
        let start = grid(surface,6.8,3.1)
        start.press(forDuration:0.45,thenDragTo:start.withOffset(CGVector(dx:-60,dy:-80)))
        expect("Standing, view moved",within:2)
        capture(app)
        tap("fitTank",in:app)
        tap("zoomOut",in:app)
        let middle = surface.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        middle.press(forDuration:0.1,thenDragTo:middle.withOffset(CGVector(dx:64,dy:50)))
        XCTAssertTrue((surface.value as? String)?.contains("view moved") == true)
        surface.pinch(withScale:1.8,velocity:2)
        let zoom = Int((app.buttons["fitTank"].value as? String ?? "").dropLast()) ?? 0
        XCTAssertGreaterThan(zoom,75)
        XCTAssertFalse((surface.value as? String)?.contains("Walking") == true)
        capture(app)
        tap("fitTank",in:app)
        XCTAssertFalse((surface.value as? String)?.contains("view moved") == true)
    }

    @MainActor
    func testDeckCoversRock() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        { "rock":{"x":0,"depth":0.74,"height":0} }
        """
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        let surface = app.descendants(matching:.any)["tankSurface"]
        // At the default 40%, the front deck projects over the center
        // of the rock. That pixel should now send Pip to the deck.
        grid(surface,5.5,5.5,height:0.4).press(forDuration:0.12,
            thenDragTo:grid(surface,7.5,7.5,height:0.4))
        XCTAssertEqual(app.staticTexts["floorTileCount"].label,"9 tiles")
        tap("doneDecorating",in:app)
        capture(app)
        grid(surface,6.8,6.8,height:0.4).tap()
        let landed = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Standing'"),object:surface)
        XCTAssertEqual(XCTWaiter.wait(for:[landed],timeout:7),.completed)
        capture(app)
    }

    @MainActor
    func testBookshelfBlocksWalkway() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {
          "bookshelf":{"x":-0.0555,"depth":0.7955,"height":0.15},
          "rock":{"x":0.01,"depth":1.24,"height":0},
          "seaweed":{"x":-0.09,"depth":0.31,"height":0},
          "fountain":{"x":0.12,"depth":0.32,"height":0}
        }
        """
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        let slider = app.sliders["Height"]
        slider.adjust(toNormalizedSliderPosition:0.22)
        let height = Double(try XCTUnwrap(Int((slider.value as? String ?? "").dropLast())))/100
        let surface = app.descendants(matching:.any)["tankSurface"]
        // The turned shelf spans all three tiles. There is no way around on foot.
        grid(surface,0.5,3.5,height:height).press(forDuration:0.1,thenDragTo:grid(surface,7.5,5.5,height:height))
        XCTAssertEqual(app.staticTexts["floorTileCount"].label,"24 tiles")
        tap("doneDecorating",in:app)
        func waitForLanding() {
            let landed = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Standing'"),object:surface)
            XCTAssertEqual(XCTWaiter.wait(for:[landed],timeout:8),.completed)
        }
        grid(surface,1.1,5.2,height:height).tap()
        waitForLanding()
        capture(app)
        grid(surface,7.1,3.25,height:height).tap()
        // The reachable prefix is walked before launching over the shelf.
        let swimming = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Approaching floor'"),object:surface)
        XCTAssertEqual(XCTWaiter.wait(for:[swimming],timeout:5),.completed)
        // Capture the horizontal crossing after the vertical ascent.
        Thread.sleep(forTimeInterval:0.75)
        capture(app)
        waitForLanding()
        capture(app)
    }

    @MainActor
    func testStackedWalkway() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Expand"].tap()
        tap("addAbove",in:app)
        tap("attachRoom",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        app.sliders["Height"].adjust(toNormalizedSliderPosition:0)
        let count = app.staticTexts["floorTileCount"]
        let surface = app.descendants(matching:.any)["tankSurface"]
        let start = grid(surface,1.5,2.5,stackedLevel:1)
        let end = grid(surface,6.5,4.5,stackedLevel:1)
        grid(surface,3.5,3.5,stackedLevel:0).press(forDuration:0.12,thenDragTo:end)
        XCTAssertEqual(count.label,"0 tiles")
        end.press(forDuration:0.12,thenDragTo:start)
        XCTAssertEqual(count.label,"18 tiles")
        app.segmentedControls.buttons["Erase"].tap()
        grid(surface,3.5,3.5,stackedLevel:1).tap()
        XCTAssertEqual(count.label,"17 tiles")
        capture(app)
        surface.pinch(withScale:1.3,velocity:1)
        XCTAssertEqual(count.label,"17 tiles")
        tap("doneDecorating",in:app)
        tap("fitTank",in:app)
        capture(app)
        app.terminate()
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        tap("floorLevel",in:app)
        app.buttons["Level 1"].tap()
        app.sliders["Height"].adjust(toNormalizedSliderPosition:0)
        XCTAssertEqual(count.label,"17 tiles")
    }

    @MainActor
    func testLayoutSurvivesRelaunch() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("decorate", in: app)
        XCTAssertFalse(app.sliders["Height"].exists)
        app.segmentedControls.buttons["Floors"].tap()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let slider = app.sliders["Height"]
        let count = app.staticTexts["floorTileCount"]
        XCTAssertTrue(slider.waitForExistence(timeout:4))
        XCTAssertEqual(count.label,"0 tiles")
        slider.adjust(toNormalizedSliderPosition:0.8)
        let percent = try XCTUnwrap(Int((slider.value as? String ?? "").dropLast()))
        XCTAssertGreaterThan(percent,40)
        let height = Double(percent)/100
        let start = grid(surface,1.5,1.5,height:height)
        let end = grid(surface,6.5,5.5,height:height)
        start.press(forDuration:0.15,thenDragTo:end)
        XCTAssertEqual(count.label,"30 tiles")
        capture(app)
        app.segmentedControls.buttons["Erase"].tap()
        grid(surface,4.5,3.5,height:height).press(forDuration:0.1,thenDragTo:grid(surface,3.5,2.5,height:height))
        XCTAssertEqual(count.label,"26 tiles")
        capture(app)
        tap("undoFloor",in:app)
        XCTAssertEqual(count.label,"30 tiles")
        app.segmentedControls.buttons["Objects"].tap()
        XCTAssertFalse(app.sliders["Height"].exists)
        tap("select-rock",in:app)
        grid(surface,2.7,4.2,height:height).tap()
        capture(app)
        tap("doneDecorating",in:app)
        capture(app)
        app.terminate()
        app.launch()
        XCTAssertTrue(surface.waitForExistence(timeout:10))
        capture(app)
        grid(surface,6.25,2.2,height:height).tap()
        let landed = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Standing'"),object:surface)
        XCTAssertEqual(XCTWaiter.wait(for:[landed],timeout:6),.completed)
        capture(app)
        tap("widgetPreview",in:app)
        capture(app)
        app.segmentedControls.buttons["Camera 2"].tap()
        capture(app)
        app.terminate()
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        slider.adjust(toNormalizedSliderPosition:0.8)
        XCTAssertEqual(count.label,"30 tiles")
        app.segmentedControls.buttons["Erase"].tap()
        grid(surface,4.5,3.5,height:height).tap()
        XCTAssertEqual(count.label,"29 tiles")
        tap("cancelDecorating",in:app)
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        slider.adjust(toNormalizedSliderPosition:0.8)
        XCTAssertEqual(count.label,"30 tiles")
    }
}

extension AquariumUITests {
    @MainActor
    func testEditorZoom() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let fit = app.buttons["fitTank"]
        let buttons = app.segmentedControls.buttons
        tap("zoomIn",in:app)
        XCTAssertEqual(fit.value as? String,"125%")
        let from = surface.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.45))
        from.press(forDuration:0.1,thenDragTo:from.withOffset(CGVector(dx:40,dy:28)))
        XCTAssertEqual(fit.value as? String,"125%")
        tap("brush",in:app)
        XCTAssertEqual(fit.value as? String,"125%")
        let canvas = surface.frame
        tap("zoomIn",in:app)
        XCTAssertEqual(fit.value as? String,"150%")
        tap("Grass",in:app)
        tap("Lagoon",in:app)
        for target in ["Front","Ceiling","Back","Floor"] {
            buttons[target].tap()
            XCTAssertEqual(fit.value as? String,"150%")
            XCTAssertEqual(surface.frame,canvas)
        }
        surface.pinch(withScale:1.35,velocity:1)
        let zoom = fit.value as? String ?? ""
        XCTAssertGreaterThan(Int(zoom.dropLast()) ?? 0,150)
        XCTAssertEqual(surface.value as? String,"Floor, 0 floor tiles, 0 glass tiles")
        for tool in ["Objects","Floors","Expand","Brush"] {
            buttons[tool].tap()
            if tool == "Objects" { tap("select-rock",in:app) }
            if tool == "Expand" {
                tap("addAbove",in:app)
                XCTAssertEqual(fit.value as? String,zoom)
                tap("cancelRoom",in:app)
            }
            XCTAssertEqual(fit.value as? String,zoom)
            XCTAssertEqual(surface.frame,canvas)
        }
        tap("cancelDecorating",in:app)
        XCTAssertEqual(fit.value as? String,zoom)
        XCTAssertTrue((surface.value as? String ?? "").contains("view moved"))
        tap("decorate",in:app)
        tap("zoomOut",in:app)
        XCTAssertLessThan(Int((fit.value as? String ?? "").dropLast()) ?? 999,Int(zoom.dropLast()) ?? 0)
        tap("fitTank",in:app)
        tap("doneDecorating",in:app)
        XCTAssertEqual(fit.value as? String,"100%")
        XCTAssertFalse((surface.value as? String ?? "").contains("view moved"))
    }

    @MainActor
    func testCeilingLayers() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let buttons = app.segmentedControls.buttons
        func stroke() {
            grid(surface,4.5,1.5,height:1).press(forDuration:0.1,
                thenDragTo:grid(surface,4.5,6.5,height:1))
        }
        tap("brush",in:app)
        buttons["Ceiling"].tap()
        buttons["Algae"].tap()
        let clear = try wallPixels(surface)
        func darkened() throws -> Int {
            let pixels = try wallPixels(surface)
            return (12..<48).reduce(0) { count,y in
                count + (24..<76).filter { x in
                    let i = (100*y+x)*4+2
                    return Int(clear[i])-Int(pixels[i]) > 45
                }.count
            }
        }
        stroke()
        XCTAssertEqual(surface.value as? String,"Ceiling, 0 floor tiles, 24 glass tiles")
        tap("undoBrush",in:app)
        XCTAssertEqual(surface.value as? String,"Ceiling, 0 floor tiles, 0 glass tiles")
        for _ in 0..<4 { stroke() }
        capture(app)
        XCTAssertGreaterThan(try darkened(),40)
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        tap("brush",in:app)
        buttons["Ceiling"].tap()
        XCTAssertEqual(surface.value as? String,"Ceiling, 0 floor tiles, 24 glass tiles")
        buttons["Scrub"].tap()
        let opaque = try darkened()
        XCTAssertGreaterThan(opaque,40)
        for _ in 0..<4 { stroke() }
        capture(app)
        XCTAssertLessThan(try darkened(),opaque/2)
        tap("cancelDecorating",in:app)
    }

    @MainActor
    func testWallPlants() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let buttons = app.segmentedControls.buttons
        func value() -> String { surface.value as? String ?? "" }
        func back() { grid(surface,0,3.5,height:0.6875).tap() }
        func front(_ v: Double) { grid(surface,8,v,height:0.6875).tap() }
        tap("brush",in:app)
        let canvas = surface.frame
        buttons["Front"].tap()
        buttons["Plants"].tap()
        XCTAssertEqual(canvas,surface.frame)
        XCTAssertTrue(app.buttons["Pearl vines"].isSelected)
        grid(surface,8,1.5,height:0.6875).press(forDuration:0.1,thenDragTo:grid(surface,8,5.5,height:0.6875))
        XCTAssertTrue(value().hasSuffix("0 wall plants"))
        front(1.5)
        front(1.5)
        XCTAssertEqual(value(),"Front, 0 floor tiles, 0 glass tiles, 1 wall plant")
        tap("undoBrush",in:app)
        XCTAssertTrue(value().hasSuffix("0 wall plants"))
        front(1.5)
        tap("Moss ledges",in:app)
        front(5.5)
        buttons["Back"].tap()
        tap("Water clover",in:app)
        back()
        XCTAssertEqual(value(),"Back, 0 floor tiles, 0 glass tiles, 3 wall plants")
        capture(app)
        buttons["Algae"].tap()
        back()
        XCTAssertEqual(value(),"Back, 0 floor tiles, 9 glass tiles")
        buttons["Scrub"].tap()
        back()
        buttons["Plants"].tap()
        XCTAssertTrue(value().hasSuffix("3 wall plants"))
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        tap("brush",in:app)
        buttons["Back"].tap()
        buttons["Plants"].tap()
        XCTAssertTrue(value().hasSuffix("3 wall plants"))
        tap("Remove",in:app)
        back()
        XCTAssertTrue(value().hasSuffix("2 wall plants"))
        buttons["Front"].tap()
        front(1.5)
        XCTAssertTrue(value().hasSuffix("1 wall plant"))
        buttons["Ceiling"].tap()
        XCTAssertFalse(buttons["Plants"].exists)
        XCTAssertTrue(buttons["Scrub"].isSelected)
        tap("cancelDecorating",in:app)
        tap("brush",in:app)
        buttons["Front"].tap()
        buttons["Plants"].tap()
        XCTAssertTrue(value().hasSuffix("3 wall plants"))
        capture(app)
        tap("cancelDecorating",in:app)
        tap("widgetPreview",in:app)
        XCTAssertTrue(buttons["Camera 2"].waitForExistence(timeout:6))
        capture(app)
        buttons["Camera 2"].tap()
        capture(app)
    }

    @MainActor
    func testPlantGrowth() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        let surface = app.descendants(matching:.any)["tankSurface"]
        let slider = app.sliders["plantGrowth"]
        func openPlants() {
            tap("brush",in:app)
            app.segmentedControls.buttons["Back"].tap()
            app.segmentedControls.buttons["Plants"].tap()
            XCTAssertTrue(slider.waitForExistence(timeout:4))
            XCTAssertTrue(app.buttons["Pearl vines"].isSelected)
            XCTAssertEqual(slider.value as? String,"0%")
        }
        func tapRoot() {
            grid(surface,0,3.5,height:0.6875).tap()
            XCTAssertEqual(surface.value as? String,"Back, 0 floor tiles, 0 glass tiles, 1 wall plant")
            XCTAssertEqual(slider.value as? String,"100%")
        }
        // A normalized slider adjustment can stop one hourly step short.
        // Drag the thumb past the track to actually reach each endpoint.
        func dragGrowth(toFull: Bool) {
            let left = slider.coordinate(withNormalizedOffset:CGVector(dx:0,dy:0.5))
            let right = slider.coordinate(withNormalizedOffset:CGVector(dx:1,dy:0.5))
            let thumb = (toFull ? left : right).withOffset(CGVector(dx:toFull ? 16 : -16,dy:0))
            let end = (toFull ? right : left).withOffset(CGVector(dx:toFull ? 8 : -8,dy:0))
            thumb.press(forDuration:0.1,thenDragTo:end)
        }
        openPlants()
        dragGrowth(toFull:true)
        XCTAssertEqual(slider.value as? String,"100%")
        tapRoot()
        capture(app)
        dragGrowth(toFull:false)
        XCTAssertEqual(slider.value as? String,"0%")
        capture(app)
        tap("undoBrush",in:app)
        XCTAssertEqual(slider.value as? String,"100%")
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        openPlants()
        tapRoot()
        XCTAssertFalse(app.buttons["undoBrush"].isEnabled)
    }

    @MainActor
    func testSurfaceBrush() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launch()
        tap("brush",in:app)
        let surface = app.descendants(matching:.any)["tankSurface"]
        let buttons = app.segmentedControls.buttons
        func value() -> String { surface.value as? String ?? "" }
        func stroke(_ u: Double) {
            grid(surface,u,1.5).press(forDuration:0.08,thenDragTo:grid(surface,u,6.5))
        }
        XCTAssertEqual(value(),"Floor, 0 floor tiles, 0 glass tiles")
        stroke(3.5)
        XCTAssertEqual(value(),"Floor, 24 floor tiles, 0 glass tiles")
        tap("undoBrush",in:app)
        XCTAssertEqual(value(),"Floor, 0 floor tiles, 0 glass tiles")
        stroke(3.5)
        tap("Grass",in:app)
        let length = app.buttons["grassLength"]
        XCTAssertTrue(length.waitForExistence(timeout:4))
        XCTAssertEqual(length.value as? String,"Medium")
        length.tap()
        let tall = app.buttons.matching(NSPredicate(format:"label == 'Tall' OR identifier == 'grassLength-Tall'")).firstMatch
        XCTAssertTrue(tall.waitForExistence(timeout:4))
        tall.tap()
        XCTAssertEqual(length.value as? String,"Tall")
        tap("Lagoon",in:app)
        XCTAssertTrue(app.buttons["Lagoon"].isSelected)
        stroke(4.5)
        tap("Pebbles",in:app)
        stroke(5.5)
        capture(app)
        tap("Clean",in:app)
        grid(surface,2.5,1.5).tap()
        XCTAssertTrue(value().contains("43 floor tiles"))
        tap("Reef",in:app)
        grid(surface,2.5,1.5).tap()
        XCTAssertTrue(value().contains("40 floor tiles"))
        buttons["Front"].tap()
        buttons["Algae"].tap()
        let a = grid(surface,8,1.5,height:0.4375)
        let b = grid(surface,8,6.5,height:0.4375)
        a.press(forDuration:0.1,thenDragTo:b)
        XCTAssertEqual(value(),"Front, 40 floor tiles, 24 glass tiles")
        capture(app)
        buttons["Scrub"].tap()
        a.press(forDuration:0.1,thenDragTo:b)
        capture(app)
        tap("undoBrush",in:app)
        buttons["Back"].tap()
        grid(surface,0,4.5,height:0.6875).tap()
        XCTAssertEqual(value(),"Back, 40 floor tiles, 33 glass tiles")
        tap("doneDecorating",in:app)
        app.terminate()
        app.launch()
        tap("brush",in:app)
        XCTAssertEqual(value(),"Floor, 40 floor tiles, 33 glass tiles")
        tap("Reef",in:app)
        stroke(3.5)
        tap("cancelDecorating",in:app)
        capture(app)
        tap("decorate",in:app)
        buttons["Brush"].tap()
        XCTAssertEqual(value(),"Floor, 40 floor tiles, 33 glass tiles")
        tap("cancelDecorating",in:app)
        tap("widgetPreview",in:app)
        XCTAssertTrue(buttons["Camera 2"].waitForExistence(timeout:6))
        capture(app)
        buttons["Camera 2"].tap()
        capture(app)
    }
}

extension AquariumUITests {
    @MainActor
    func testPartialShelfDuringZoom() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        for direction in [-1.0,1.0] {
            app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
            app.launchEnvironment["AquariumTestLayout"] = """
            {"bookshelf":{"x":\(0.37*direction),"depth":0.50,"height":0}}
            """
            app.launch()
            let surface = app.descendants(matching:.any)["tankSurface"]
            let plus = app.buttons["zoomIn"]
            XCTAssertTrue(plus.waitForExistence(timeout:8))
            // At 225% the shelf's center has crossed the side of the screen.
            // Its wooden end should still reach the outermost columns.
            for _ in 0..<5 { plus.tap() }
            XCTAssertEqual(app.buttons["fitTank"].value as? String,"225%")
            let pixels = try wallPixels(surface)
            var wood = 0
            for y in 32..<75 {
                for x in 0..<8 {
                    let i = (y*100+(direction > 0 ? 99-x : x))*4
                    if Int(pixels[i])-Int(pixels[i+2]) > 48 && pixels[i+1] < 230 { wood += 1 }
                }
            }
            XCTAssertGreaterThan(wood,12,"Shelf disappeared while zooming on side \(direction)")
            app.terminate()
        }
    }

    @MainActor
    func testPartialShelfDuringPan() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AquariumTestSave"] = UUID().uuidString
        app.launchEnvironment["AquariumTestLayout"] = """
        {"bookshelf":{"x":0.37,"depth":0.50,"height":0}}
        """
        app.launch()
        tap("decorate",in:app)
        app.segmentedControls.buttons["Floors"].tap()
        let surface = app.descendants(matching:.any)["tankSurface"]
        // A separate deck creates a foreground mask. It must not crop a
        // shelf on the other side of the tank when the view moves.
        grid(surface,1.5,6.5,height:0.4).tap()
        tap("doneDecorating",in:app)
        tap("zoomIn",in:app)
        let start = surface.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.35))
        let end = surface.coordinate(withNormalizedOffset:CGVector(dx:0.45,dy:0.35))
        start.press(forDuration:0.12,thenDragTo:end)
        capture(app)
        let pixels = try wallPixels(surface)
        var wood = 0
        for y in 39..<64 {
            for x in 92..<100 {
                let i = (y*100+x)*4
                if Int(pixels[i])-Int(pixels[i+2]) > 48 && pixels[i+1] < 230 { wood += 1 }
            }
        }
        XCTAssertGreaterThan(wood,12,"The visible end of the shelf must survive a pan")
    }
}
