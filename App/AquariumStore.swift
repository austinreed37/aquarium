import SwiftUI
import WidgetKit

struct ActivityCommand: Equatable {
    let id = UUID()
    let target: Decoration
}

@MainActor final class AquariumStore: ObservableObject {
    @Published private(set) var tank = Tank()
    @Published private(set) var saveID: UUID?
    // Stable for edits to one local home, independent of any surviving Keychain session.
    private(set) var lineage = UUID()
    @Published private(set) var homeID = UUID()
    @Published private(set) var isStarter = true
    @Published private(set) var recoveryRequired = true
    private let files: HomeFiles
    private let reloadWidget: Bool
    private var state = HomeFiles.Inspection()
    var choices: [HomeFiles.Choice] { state.choices }
    var damaged: Bool { state.damaged }
    @Published private(set) var command: ActivityCommand?
    @Published var question: Int?
    @Published var saveError = false
    private var lastPrompt: Date?

    init(files: HomeFiles = .current, reloadWidget: Bool = true) {
        self.files = files
        self.reloadWidget = reloadWidget
        openHome()
    }

    func openHome() {
        guard recoveryRequired else { return }
        do { state = try files.inspect() }
        catch {
            // Protected data might only be unavailable until the next unlock.
            state = HomeFiles.Inspection()
            recoveryRequired = true
            return
        }
        recoveryRequired = state.recoveryRequired
        guard !recoveryRequired else { return }
        let saved = choices.first
        tank = saved?.tank ?? Tank.starter()
        isStarter = saved?.isStarter ?? true
        if let existing = saved?.lineage { lineage = existing }
        saveID = saved?.saveID
        let startGrowth = tank.care?.ceilingStarted == nil
        prepareHome()
        #if DEBUG
        if files.prefix.hasPrefix("test-") { return }
        #endif
        if saved == nil { tank.reefSeed = .random(in:.min ... .max) }
        if startGrowth || saved?.id != files.target || saved?.lineage == nil { persist(edited:false) }
    }

    private func prepareHome() {
        if tank.care == nil { tank.care = SurfaceCare() }
        else if tank.care?.ceilingStarted == nil { tank.care?.ceilingStarted = SurfaceCare.hour }
        if tank.swimmerPose == nil { placeSnapshotOnFloor() }
    }

    func chooseHome(_ choice: HomeFiles.Choice?) throws {
        guard recoveryRequired, state.recoveryRequired,
              choice.map({ candidate in choices.contains { $0.id == candidate.id } }) ??
                  (choices.isEmpty && damaged) else { throw CocoaError(.fileReadCorruptFile) }
        tank = choice?.tank ?? Tank()
        if choice == nil { tank.reefSeed = .random(in:.min ... .max) }
        prepareHome()
        try replace(tank,starter:choice?.isStarter ?? true)
    }

    func restoreHome(_ restored: Tank) throws {
        guard !recoveryRequired, restored.plan.isValid,
              Tank.decode(try JSONEncoder().encode(restored)) == restored else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try replace(restored,starter:false)
    }

    private func replace(_ home: Tank, starter: Bool) throws {
        try commit(home,starter:starter,replacing:true)
        question = nil
        command = nil
        lastPrompt = nil
        homeID = UUID()
        recoveryRequired = false
    }

    func arrange(_ draft: Tank) {
        guard draft.plan.isValid else { return }
        let rearranged = tank.attachments != draft.attachments || tank.positions != draft.positions || tank.plan != draft.plan ||
            tank.facing != draft.facing || tank.layers != draft.layers
        guard rearranged || tank.care != draft.care else { return }
        tank.care = draft.care
        guard rearranged else { persist(); return }
        tank.attachments = draft.attachments
        tank.positions = draft.positions
        tank.facing = draft.facing
        tank.layers = draft.layers
        tank.plan = draft.plan
        for i in tank.cameras.indices {
            if let site = tank.cameras[i].room, !tank.plan.rooms.contains(site) { tank.cameras[i].room = nil }
        }
        if let site = tank.swimmerSite, !draft.plan.rooms.contains(site) {
            tank.swimmerSite = nil
            tank.swimmer = .home
        }
        tank.moment = nil
        placeSnapshotOnFloor()
        persist()
    }
    // New and rearranged layouts use the same supported spawn in the
    // preview and app. Avoid writing a new save just for viewing an old one.
    private func placeSnapshotOnFloor() {
        var motion = TankMotion()
        motion.prepare(in:tank)
        tank.swimmer = motion.position
        tank.swimmerSite = motion.site
        tank.swimmerPose = motion.pose
        tank.swimmerHost = nil
    }

    // Only replace cosmetic fields. The simulation may have updated habits
    // and widget snapshots since the player opened the editor.
    func saveLook(name: String, look: Appearance) -> Bool {
        guard !recoveryRequired else { return false }
        var updated = tank
        updated.residents[0].name = name
        updated.residents[0].appearanceV1 = look
        do {
            try commit(updated,starter:false)
            return true
        } catch { return false }
    }
    func saveCameras(_ cameras: [Camera]) {
        tank.cameras = cameras
        persist()
    }
    func saveGlass(_ glass: GlassOpacity) {
        guard glass != tank.glass else { return }
        tank.glass = glass
        persist()
    }
    func remember(_ motion: TankMotion, moment: Decoration? = nil, finishedWalk: Bool = false) {
        guard !recoveryRequired else { return }
        tank.swimmer = motion.position
        tank.swimmerSite = tank.plan.rooms.contains(motion.site) ? motion.site : nil
        tank.swimmerPose = motion.pose
        tank.swimmerHost = motion.currentProp
        if finishedWalk { tank.moment = nil }
        if let moment {
            tank.moment = Moment(kind:moment,started:.now,center:motion.position,pose:motion.pose,
                                 activitySource:motion.companions.contains(.tv) ? .tv : nil)
        }
        persist(edited:moment != nil || finishedWalk)
    }

    // Only the requested activity earns a favorite. Visiting never changes
    // personality, home position, questions or the widget's latest moment.
    func learnVisiting(_ kind: Decoration) {
        guard !recoveryRequired else { return }
        let old = tank.residents[0].favorites?[kind] ?? 0
        guard old < 8 else { return }
        var favorites = tank.residents[0].favorites ?? [:]
        favorites[kind] = old + 1
        tank.residents[0].favorites = favorites
        persist()
    }

    func learn(from kind: Decoration) {
        tank.residents[0].respond(to: kind)
        let person = tank.residents[0]
        if question == nil, person.interactions - person.lastChoice >= 3,
           Date().timeIntervalSince(lastPrompt ?? .distantPast) > 60 {
            lastPrompt = Date()
            question = 0
        }
        persist()
    }
    func answer(_ choice: Decoration?) {
        guard question != nil else { return }
        let count = tank.residents[0].interactions
        tank.residents[0].lastChoice = count
        if let choice {
            tank.residents[0].respond(to: choice, decision: true)
            command = ActivityCommand(target: choice)
        }
        question = nil
        persist()
    }
    private func persist(edited: Bool = true) {
        guard !recoveryRequired else { return }
        if edited { isStarter = false }
        do { try commit(tank,starter:isStarter) }
        catch {
            saveID = nil
            saveError = true
        }
    }

    private func commit(_ updated: Tank, starter: Bool, replacing: Bool = false) throws {
        let next = replacing ? UUID() : lineage
        let token = try files.write(updated,starter:starter,lineage:next,state:&state,replacing:replacing)
        lineage = next
        if updated != tank { tank = updated }
        isStarter = starter
        saveID = token
        if reloadWidget { WidgetCenter.shared.reloadTimelines(ofKind:"AquariumWidget") }
    }
}
