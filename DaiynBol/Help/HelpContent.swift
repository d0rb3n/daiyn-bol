import Foundation

/// One short instruction. Text lives in the String Catalog:
/// "guide.<guide>.<id>" and, if `hasNote`, "guide.<guide>.<id>.note".
struct GuideStep: Identifiable {
    let id: String
    let symbol: String
    var hasNote = false
}

/// A step-by-step guide. All advice is fixed text from official sources
/// (named at the bottom of each screen); nothing is generated.
struct Guide: Identifiable, Hashable {
    let id: String
    let symbol: String
    let steps: [GuideStep]
    /// Source keys shown under the steps.
    let sources: [String]
    /// Numbers offered as call buttons at the bottom.
    var callNumbers: [String] = ["112"]

    var titleKey: String { "guide.\(id).title" }
    var introKey: String { "guide.\(id).intro" }
    func key(_ step: GuideStep) -> String { "guide.\(id).\(step.id)" }

    static func == (a: Guide, b: Guide) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

enum HelpContent {
    // MARK: Earthquake

    static let shaking = Guide(id: "shaking", symbol: "waveform.path.ecg", steps: [
        GuideStep(id: "calm", symbol: "lungs", hasNote: true),
        GuideStep(id: "ground", symbol: "door.left.hand.open"),
        GuideStep(id: "upper", symbol: "building.2", hasNote: true),
        GuideStep(id: "cover", symbol: "table.furniture"),
        GuideStep(id: "away", symbol: "window.vertical.closed"),
        GuideStep(id: "kids", symbol: "figure.and.child.holdinghands"),
        GuideStep(id: "fire", symbol: "flame"),
        GuideStep(id: "outside", symbol: "tree"),
        GuideStep(id: "car", symbol: "car"),
    ], sources: ["source.dchs", "source.egov"])

    static let after = Guide(id: "after", symbol: "checkmark.shield", steps: [
        GuideStep(id: "injuries", symbol: "cross.case"),
        GuideStep(id: "exit", symbol: "figure.stairs", hasNote: true),
        GuideStep(id: "utilities", symbol: "bolt.slash"),
        GuideStep(id: "bag", symbol: "bag"),
        GuideStep(id: "point", symbol: "mappin.and.ellipse", hasNote: true),
        GuideStep(id: "aftershocks", symbol: "exclamationmark.triangle", hasNote: true),
        GuideStep(id: "help", symbol: "person.2"),
        GuideStep(id: "rumors", symbol: "radio", hasNote: true),
        GuideStep(id: "phone", symbol: "message"),
    ], sources: ["source.dchs", "source.egov"])

    static let trapped = Guide(id: "trapped", symbol: "square.stack.3d.down.right", steps: [
        GuideStep(id: "calm", symbol: "lungs"),
        GuideStep(id: "dust", symbol: "facemask"),
        GuideStep(id: "still", symbol: "hand.raised"),
        GuideStep(id: "noflame", symbol: "flame"),
        GuideStep(id: "knock", symbol: "hammer", hasNote: true),
        GuideStep(id: "phone", symbol: "iphone", hasNote: true),
    ], sources: ["source.dchs", "source.ready"])

    static let earthquake = [shaking, after, trapped]

    // MARK: First aid

    static let bleeding = Guide(id: "bleeding", symbol: "drop", steps: [
        GuideStep(id: "call", symbol: "phone"),
        GuideStep(id: "press", symbol: "hand.point.down", hasNote: true),
        GuideStep(id: "more", symbol: "square.stack"),
        GuideStep(id: "tourniquet", symbol: "clock", hasNote: true),
    ], sources: ["source.ifrc"], callNumbers: ["103", "112"])

    static let unconscious = Guide(id: "unconscious", symbol: "person.fill.questionmark", steps: [
        GuideStep(id: "safe", symbol: "eye"),
        GuideStep(id: "check", symbol: "speaker.wave.2", hasNote: true),
        GuideStep(id: "breathing", symbol: "bed.double", hasNote: true),
        GuideStep(id: "cpr", symbol: "heart", hasNote: true),
    ], sources: ["source.ifrc"], callNumbers: ["103", "112"])

    static let fracture = Guide(id: "fracture", symbol: "bandage", steps: [
        GuideStep(id: "still", symbol: "hand.raised", hasNote: true),
        GuideStep(id: "nostraighten", symbol: "xmark"),
        GuideStep(id: "fix", symbol: "rectangle.portrait.and.arrow.right"),
        GuideStep(id: "call", symbol: "phone"),
    ], sources: ["source.ifrc"], callNumbers: ["103", "112"])

    static let crush = Guide(id: "crush", symbol: "square.stack.3d.down.forward", steps: [
        GuideStep(id: "short", symbol: "timer", hasNote: true),
        GuideStep(id: "long", symbol: "exclamationmark.octagon", hasNote: true),
        GuideStep(id: "watch", symbol: "eye"),
    ], sources: ["source.stjohn"], callNumbers: ["103", "112"])

    static let burns = Guide(id: "burns", symbol: "flame", steps: [
        GuideStep(id: "cool", symbol: "drop", hasNote: true),
        GuideStep(id: "rings", symbol: "circle.dashed"),
        GuideStep(id: "noOil", symbol: "xmark"),
        GuideStep(id: "cover", symbol: "bandage"),
    ], sources: ["source.ifrc"], callNumbers: ["103", "112"])

    static let firstAid = [bleeding, unconscious, fracture, crush, burns]

    // MARK: Emergency numbers (Kazakhstan, egov.kz)

    struct Number: Identifiable {
        let number: String
        let symbol: String
        var id: String { number }
        var titleKey: String { "number.\(number)" }
        var noteKey: String { "number.\(number).note" }
    }

    static let numbers = [
        Number(number: "112", symbol: "sos"),
        Number(number: "101", symbol: "flame"),
        Number(number: "102", symbol: "shield"),
        Number(number: "103", symbol: "cross"),
        Number(number: "104", symbol: "smoke"),
    ]

    // MARK: Myths

    static let myths = ["doorway", "triangle", "runout", "lift", "predict", "candle"]
}
