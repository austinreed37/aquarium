import SwiftUI
import WidgetKit

struct ActivityCommand: Equatable {
    let id = UUID()
    let target: Decoration
}

@MainActor final class AquariumStore: ObservableObject {
    @Published private(set) var tank = Tank.read()
    @Published private(set) var command: ActivityCommand?
    @Published var question: Int?
    @Published var saveError = false
    private var lastPrompt: Date?

    init() {
        // Only the app seeds a new tank. Never replace an unreadable save on launch.
        #if DEBUG
        if UUID(uuidString:ProcessInfo.processInfo.environment["AquariumTestSave"] ?? "") != nil { return }
        #endif
        guard !Tank.hasExistingSave else { return }
        tank.reefSeed = .random(in: .min ... .max)
        persist()
    }

    func arrange(_ draft: Tank) {
        guard draft.plan.isValid, tank.positions != draft.positions || tank.plan != draft.plan || tank.facing != draft.facing else { return }
        tank.positions = draft.positions
        tank.facing = draft.facing
        tank.plan = draft.plan
        for i in tank.cameras.indices {
            if let site = tank.cameras[i].room, !tank.plan.rooms.contains(site) { tank.cameras[i].room = nil }
        }
        if let site = tank.swimmerSite, !draft.plan.rooms.contains(site) {
            tank.swimmerSite = nil
            tank.swimmer = .home
        }
        tank.moment = nil
        persist()
    }
    // Only replace cosmetic fields. The simulation may have updated habits
    // and widget snapshots since the player opened the editor.
    func saveLook(name: String, look: Appearance) -> Bool {
        var updated = tank
        updated.residents[0].name = name
        updated.residents[0].appearanceV1 = look
        do {
            try updated.save()
            tank = updated
            WidgetCenter.shared.reloadTimelines(ofKind:"AquariumWidget")
            return true
        } catch { return false }
    }
    func toggleGlass() {
        tank.frontGlass = !tank.showsFrontGlass
        persist()
    }
    func saveCameras(_ cameras: [Camera]) {
        tank.cameras = cameras
        persist()
    }
    func remember(_ position: TankPoint, site: Site = .main, moment: Decoration? = nil) {
        tank.swimmer = position
        tank.swimmerSite = tank.plan.rooms.contains(site) ? site : nil
        if let moment { tank.moment = Moment(kind:moment, started:.now) }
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
    private func persist() {
        do {
            try tank.save()
            WidgetCenter.shared.reloadTimelines(ofKind:"AquariumWidget")
        } catch { saveError = true }
    }
}
