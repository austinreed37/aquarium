import Foundation

/// Isolated roots exercise the same startup and commit paths as a normal launch.
@main @MainActor
struct HomeChecks {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("home-checks-\(UUID())")
        let group = root.appendingPathComponent("group")
        let support = root.appendingPathComponent("support")
        try fm.createDirectory(at:group,withIntermediateDirectories:true)
        try fm.createDirectory(at:support,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        let files = HomeFiles(primary:group,alternate:support)
        func open(_ location: HomeFiles) -> AquariumStore {
            AquariumStore(files:location,reloadWidget:false)
        }

        // First launch, backgrounding alone and a real offline wardrobe change.
        let starter = open(HomeFiles(primary:support))
        precondition(starter.isStarter && starter.saveID != nil)
        let initialID = starter.saveID
        let initialLineage = starter.lineage
        var motion = TankMotion()
        motion.prepare(in:starter.tank)
        starter.remember(motion)
        precondition(starter.isStarter && starter.saveID != initialID)
        precondition(starter.saveLook(name:"Bea",look:Appearance()))
        let offline = open(HomeFiles(primary:support))
        precondition(offline.lineage == initialLineage)
        precondition(!offline.isStarter && offline.saveID == starter.saveID && offline.tank == starter.tank)

        // App Group becomes available after using Application Support.
        let original = try Data(contentsOf:HomeFiles(primary:support).target)
        let upgraded = open(files)
        precondition(upgraded.lineage == initialLineage)
        precondition(!upgraded.recoveryRequired && upgraded.tank == starter.tank)
        precondition(fm.fileExists(atPath:files.target.path))
        let unchanged = try Data(contentsOf:HomeFiles(primary:support).target)
        precondition(original == unchanged)
        var expected = upgraded.tank
        expected.residents[0].favorites = [.tv:1]
        let previousToken = upgraded.saveID
        upgraded.learnVisiting(.tv)
        let reopened = open(files)
        precondition(!reopened.recoveryRequired && reopened.tank == expected && reopened.saveID != previousToken)
        precondition(reopened.saveID == upgraded.saveID)

        // A later edit in the alternate location reopens the choice. No
        // background, wardrobe or sync action may choose on the player's behalf.
        precondition(offline.saveLook(name:"Sam",look:Appearance()))
        let conflict = open(files)
        precondition(conflict.recoveryRequired && conflict.choices.count == 2 && conflict.saveID == nil)
        let beforeChoice = try Data(contentsOf:files.target)
        conflict.remember(motion)
        precondition(!conflict.saveLook(name:"Overwrite",look:Appearance()))
        do { try conflict.restoreHome(expected); fatalError("restore bypassed choice") } catch {}
        let afterBackground = try Data(contentsOf:files.target)
        precondition(beforeChoice == afterBackground)
        let sam = conflict.choices.first { $0.tank.residents[0].name == "Sam" }!
        try conflict.chooseHome(sam)
        precondition(!conflict.recoveryRequired && conflict.tank == offline.tank)
        let selected = open(files)
        precondition(selected.lineage == conflict.lineage && selected.lineage != initialLineage)
        precondition(!selected.recoveryRequired && selected.tank == offline.tank)
        let archives = try fm.contentsOfDirectory(at:group,includingPropertiesForKeys:nil)
            .filter { $0.lastPathComponent.hasPrefix("tank-before-") }
        let archived = try Data(contentsOf:archives.first!)
        precondition(archived == beforeChoice)

        // A valid restore changes the motion identity. Invalid backups and
        // stale model instances cannot replace the last committed home.
        let homeID = selected.homeID
        let previousLineage = selected.lineage
        let stale = open(files)
        var invalid = expected
        invalid.cameras = []
        do { try selected.restoreHome(invalid); fatalError("accepted invalid restore") } catch {}
        precondition(selected.homeID == homeID && selected.tank == offline.tank)
        try selected.restoreHome(expected)
        precondition(selected.lineage != previousLineage && open(files).lineage == selected.lineage)
        do { try stale.restoreHome(expected); fatalError("accepted stale restore") } catch {}
        precondition(stale.lineage == previousLineage)
        precondition(selected.homeID != homeID && selected.tank == expected)
        precondition(!stale.saveLook(name:"Stale",look:Appearance()))
        precondition(open(files).tank == expected)

        // Never silently replace an unreadable v3, even with a valid v2.
        let isolated = HomeFiles(primary:root)
        let damaged = Data("incomplete".utf8)
        try damaged.write(to:isolated.target)
        let blocked = open(isolated)
        blocked.remember(motion)
        precondition(blocked.recoveryRequired && blocked.damaged && blocked.choices.isEmpty)
        let unreadable = try Data(contentsOf:isolated.target)
        precondition(unreadable == damaged)
        let legacy = root.appendingPathComponent("tank-v2.json")
        let legacyBytes = try JSONEncoder().encode(expected)
        try legacyBytes.write(to:legacy)
        blocked.openHome()
        precondition(blocked.recoveryRequired && blocked.choices.count == 1)
        try blocked.chooseHome(blocked.choices.first)
        precondition(!blocked.recoveryRequired && open(isolated).tank == expected)
        let retained = try Data(contentsOf:legacy)
        precondition(retained == legacyBytes)

        // A reinstall and a pre-lineage v3 both need a new local identity,
        // even when an account session survived separately in Keychain.
        let clean = HomeFiles(primary:root.appendingPathComponent("reinstalled"))
        let fresh = open(clean)
        precondition(fresh.isStarter && fresh.lineage != selected.lineage)
        var old = try JSONSerialization.jsonObject(with:original) as! [String:Any]
        old["lineage"] = nil
        try JSONSerialization.data(withJSONObject:old).write(to:clean.target)
        let migrated = open(clean)
        precondition(migrated.tank == starter.tank && migrated.lineage != initialLineage)
        precondition(migrated.lineage != fresh.lineage && open(clean).lineage == migrated.lineage)
        print("Home checks passed")
    }
}
