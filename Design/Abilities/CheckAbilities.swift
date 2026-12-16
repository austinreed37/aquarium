// Standalone design check. Run with swift CheckAbilities.swift from this folder.
import Foundation

struct Catalog: Decodable {
    enum Slot: String, Decodable { case decoration, outfit, gear }
    enum Phase: String, Decodable { case existing, proposed, visits }
    enum Trigger: String, Decodable { case arriveAtProp, completeProp, inspectChest, collectFragile }
    enum Effect: String, Decodable { case hide, rest, chase, harvest, rememberPose, dream, portrait, ride, shower, sketch, openChest, floatFind
        case playBeat, hang, tow, toggleGlow, peek, doodle, tiptoe, read, bounce, lounge
        case settle, inspect, watch, perch, rummage, cozyRead, sandAngel, bathe, toss }
    struct Item: Decodable {
        let id, name, ability, hint: String
        let slot: Slot
        let phase: Phase
        let trigger: Trigger
        let effect: Effect
        let requiresProp: String?
        let durationSeconds: Double?
        let consumedOnSuccess: Bool?
        let anchor, flashAnchor: [Int]?
        let cue, anchorName: String?
        let distinctActivities: Int?
    }
    let version: Int
    let items: [Item]

    func check() {
        precondition(version == 2)
        precondition(Set(items.map(\.id)).count == items.count)
        let props = Set(items.filter { $0.slot == .decoration }.map(\.id))
        let existing: Set<String> = ["seaweed", "rock", "fountain"]
        precondition(props == existing.union(["oyster", "mirror", "bed", "camera", "bubbler", "ladder", "duck", "lamp", "plant", "desk", "carpet", "bookshelf", "beanbag", "couch",
            "armchair", "table", "tv", "stool", "nightstand", "nook", "rug", "tub", "hamper"]))
        for item in items {
            precondition(![item.id, item.name, item.ability, item.hint].contains(""))
            switch item.slot {
            case .decoration:
                precondition(item.trigger == .arriveAtProp)
                precondition(item.phase == (existing.contains(item.id) ? .existing : .proposed))
                if item.phase == .proposed {
                    precondition(item.anchor != nil && item.cue?.isEmpty == false && item.anchorName?.isEmpty == false)
                    precondition((item.id == "camera") == (item.flashAnchor != nil))
                    for point in [item.anchor, item.flashAnchor].compactMap({ $0 }) {
                        precondition(point.count == 2 && point.allSatisfy { (0..<32).contains($0) })
                    }
                }
            case .outfit:
                precondition(item.phase == .proposed && props.contains(item.requiresProp ?? ""))
            case .gear:
                precondition(item.phase == .visits && item.consumedOnSuccess != nil)
            }
            if item.slot != .gear { precondition((item.durationSeconds ?? 0) > 0) }
        }
    }

    // Pure lookup for a single event. The caller owns inventory, animation and persistence.
    func propEffects(_ event: Trigger, prop: String, outfit: String?) -> [Effect] {
        items.filter { item in
            guard item.trigger == event else { return false }
            switch item.slot {
            case .decoration: return item.id == prop
            case .outfit: return item.id == outfit && item.requiresProp == prop
            case .gear: return false
            }
        }.map(\.effect)
    }

    enum Encounter {
        case chest(seal: String, keySeal: String?, unlocked: Bool)
        case fragile(hasSpace: Bool)
    }

    func visitEffect(gear: String?, encounter: Encounter, spent: Bool) -> Effect? {
        guard !spent, let item = items.first(where: { $0.id == gear && $0.slot == .gear }) else { return nil }
        switch encounter {
        case let .chest(seal, keySeal, unlocked):
            guard item.trigger == .inspectChest, !unlocked, !seal.isEmpty, seal == keySeal else { return nil }
        case let .fragile(hasSpace):
            guard item.trigger == .collectFragile, hasSpace else { return nil }
        }
        return item.effect
    }
}

let data = try Data(contentsOf: URL(fileURLWithPath: "Catalog.json"))
let catalog = try JSONDecoder().decode(Catalog.self, from: data)
catalog.check()
precondition(catalog.propEffects(.arriveAtProp, prop: "rock", outfit: "courier") == [.rest, .sketch])
precondition(catalog.propEffects(.arriveAtProp, prop: "rock", outfit: "tide") == [.rest])
precondition(catalog.propEffects(.arriveAtProp, prop: "seaweed", outfit: nil) == [.hide])
precondition(catalog.propEffects(.completeProp, prop: "seaweed", outfit: "slicker") == [.shower])
precondition(catalog.propEffects(.arriveAtProp, prop: "fountain", outfit: "tide") == [.chase])
precondition(catalog.propEffects(.completeProp, prop: "fountain", outfit: "tide") == [.ride])
precondition(catalog.propEffects(.completeProp, prop: "fountain", outfit: "slicker").isEmpty)
let chest = Catalog.Encounter.chest(seal: "tidepool", keySeal: "tidepool", unlocked: false)
precondition(catalog.visitEffect(gear: "key", encounter: chest, spent: false) == .openChest)
precondition(catalog.visitEffect(gear: "key", encounter: chest, spent: true) == nil)
precondition(catalog.visitEffect(gear: "key", encounter: .chest(seal: "reef", keySeal: "tidepool", unlocked: false), spent: false) == nil)
precondition(catalog.visitEffect(gear: "satchel", encounter: chest, spent: false) == nil)
precondition(catalog.visitEffect(gear: "satchel", encounter: .fragile(hasSpace: true), spent: false) == .floatFind)
precondition(catalog.visitEffect(gear: "satchel", encounter: .fragile(hasSpace: false), spent: false) == nil)
precondition(catalog.visitEffect(gear: "satchel", encounter: .fragile(hasSpace: true), spent: true) == nil)

// Example for one household, one resident and one copy of each decoration.
// Call once for each completed activity. Interrupted activities skip this step.
struct Scene {
    var progress = Set<String>()
    var pearlReady = false
    var previousPose: String?
    var photo: String?
    var suggested: String?

    enum Result: Equatable {
        case pearlGrew, collectedPearl, pose(String), revisit(String), snapshot
    }

    mutating func finish(_ id: String, appearance: String, using catalog: Catalog,
                         local: Bool = true, available: Set<String> = []) -> [Result] {
        guard let item = catalog.items.first(where: { $0.id == id && $0.slot == .decoration }) else { return [] }
        var events: [Result] = []
        switch item.effect {
        case .harvest:
            if local && pearlReady {
                pearlReady = false
                progress.removeAll()
                events.append(.collectedPearl)
            }
        case .rememberPose:
            events.append(.pose(previousPose ?? appearance))
            previousPose = appearance
        case .dream:
            if let next = suggested, available.contains(next), ["rock", "seaweed", "fountain"].contains(next) {
                events.append(.revisit(next))
            }
        case .portrait:
            if photo == nil {
                photo = appearance
                events.append(.snapshot)
            }
        default: break
        }
        if local && item.effect != .harvest && !pearlReady,
           let target = catalog.items.first(where: { $0.effect == .harvest })?.distinctActivities {
            progress.insert(id)
            if progress.count == target {
                pearlReady = true
                events.append(.pearlGrew)
            }
        }
        return events
    }
}

var home = Scene()
precondition(catalog.propEffects(.arriveAtProp, prop: "oyster", outfit: "tide") == [.harvest])
precondition(catalog.propEffects(.arriveAtProp, prop: "mirror", outfit: "slicker") == [.rememberPose])
precondition(catalog.propEffects(.arriveAtProp, prop: "bed", outfit: "courier") == [.dream])
precondition(catalog.propEffects(.arriveAtProp, prop: "camera", outfit: nil) == [.portrait])
for prop in ["rock", "rock", "seaweed"] { _ = home.finish(prop, appearance:"teal", using:catalog) }
precondition(!home.pearlReady && home.progress.count == 2)
precondition(home.finish("mirror", appearance:"mask", using:catalog, local:false) == [.pose("mask")])
precondition(home.finish("mirror", appearance:"teal", using:catalog) == [.pose("mask"), .pearlGrew])
precondition(home.finish("oyster", appearance:"mask", using:catalog, local:false).isEmpty && home.pearlReady)
precondition(home.finish("oyster", appearance:"teal", using:catalog) == [.collectedPearl])
precondition(home.finish("oyster", appearance:"teal", using:catalog).isEmpty && home.progress.isEmpty)
home.suggested = "fountain"
precondition(home.finish("bed", appearance:"teal", using:catalog, available:["fountain"]) == [.revisit("fountain")])
precondition(home.finish("bed", appearance:"teal", using:catalog).isEmpty)
precondition(home.finish("camera", appearance:"teal", using:catalog) == [.snapshot])
precondition(home.finish("camera", appearance:"gold", using:catalog).isEmpty && home.photo == "teal")
home.photo = nil
precondition(home.finish("camera", appearance:"gold", using:catalog) == [.snapshot] && home.photo == "gold")
precondition(catalog.propEffects(.arriveAtProp, prop: "bubbler", outfit: nil) == [.playBeat])
precondition(catalog.propEffects(.arriveAtProp, prop: "ladder", outfit: nil) == [.hang])
precondition(catalog.propEffects(.arriveAtProp, prop: "duck", outfit: nil) == [.tow])
precondition(catalog.propEffects(.arriveAtProp, prop: "lamp", outfit: nil) == [.toggleGlow])
precondition(catalog.propEffects(.arriveAtProp, prop: "plant", outfit: nil) == [.peek])
precondition(catalog.propEffects(.arriveAtProp, prop: "desk", outfit: nil) == [.doodle])
precondition(catalog.propEffects(.arriveAtProp, prop: "carpet", outfit: nil) == [.tiptoe])
precondition(catalog.propEffects(.arriveAtProp, prop: "bookshelf", outfit: nil) == [.read])
precondition(catalog.propEffects(.arriveAtProp, prop: "beanbag", outfit: nil) == [.bounce])
precondition(catalog.propEffects(.arriveAtProp, prop: "couch", outfit: nil) == [.lounge])
precondition(catalog.propEffects(.arriveAtProp, prop: "armchair", outfit: nil) == [.settle])
precondition(catalog.propEffects(.arriveAtProp, prop: "table", outfit: nil) == [.inspect])
precondition(catalog.propEffects(.arriveAtProp, prop: "tv", outfit: nil) == [.watch])
precondition(catalog.propEffects(.arriveAtProp, prop: "stool", outfit: nil) == [.perch])
precondition(catalog.propEffects(.arriveAtProp, prop: "nightstand", outfit: nil) == [.rummage])
precondition(catalog.propEffects(.arriveAtProp, prop: "nook", outfit: nil) == [.cozyRead])
precondition(catalog.propEffects(.arriveAtProp, prop: "rug", outfit: nil) == [.sandAngel])
precondition(catalog.propEffects(.arriveAtProp, prop: "tub", outfit: nil) == [.bathe])
precondition(catalog.propEffects(.arriveAtProp, prop: "hamper", outfit: nil) == [.toss])
print("Catalog v\(catalog.version) passed for \(catalog.items.count) items and 48 interaction checks.")
