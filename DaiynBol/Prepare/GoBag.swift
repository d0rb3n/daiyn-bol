import Foundation

/// One thing to put in the emergency bag ("тревожный чемоданчик").
struct GoBagItem: Identifiable {
    let id: String
    /// true = named in the МЧС РК / ДЧС Алматы recommendations (January 2024);
    /// false = added by us. Shown in the UI, so the source is never hidden.
    let official: Bool
    /// Optional short "why" line.
    let hasNote: Bool

    var titleKey: String { "bag.\(id)" }
    var noteKey: String { "bag.\(id).note" }
}

struct GoBagGroup: Identifiable {
    let id: String
    let symbol: String
    let items: [GoBagItem]
    /// Personal items ("if this is about you") are not counted in the progress,
    /// so nobody is told their bag is "incomplete" for lacking a hearing aid battery.
    var isPersonal = false

    var titleKey: String { "bag.group.\(id)" }
}

enum GoBag {
    static let groups: [GoBagGroup] = [
        GoBagGroup(id: "docs", symbol: "doc.text", items: [
            GoBagItem(id: "docs", official: true, hasNote: false),
            GoBagItem(id: "copies", official: false, hasNote: true),
            GoBagItem(id: "cash", official: true, hasNote: true),
            GoBagItem(id: "contacts", official: false, hasNote: true),
        ]),
        GoBagGroup(id: "food", symbol: "drop", items: [
            GoBagItem(id: "water", official: true, hasNote: true),
            GoBagItem(id: "canned", official: true, hasNote: false),
            GoBagItem(id: "energy", official: true, hasNote: false),
        ]),
        GoBagGroup(id: "health", symbol: "cross.case", items: [
            GoBagItem(id: "firstaid", official: true, hasNote: true),
            GoBagItem(id: "meds", official: false, hasNote: true),
            GoBagItem(id: "hygiene", official: true, hasNote: false),
            GoBagItem(id: "masks", official: false, hasNote: true),
        ]),
        GoBagGroup(id: "light", symbol: "flashlight.on.fill", items: [
            GoBagItem(id: "flashlight", official: true, hasNote: false),
            GoBagItem(id: "radio", official: true, hasNote: true),
            GoBagItem(id: "powerbank", official: true, hasNote: false),
            GoBagItem(id: "whistle", official: true, hasNote: true),
            GoBagItem(id: "matches", official: true, hasNote: false),
        ]),
        GoBagGroup(id: "warm", symbol: "thermometer.snowflake", items: [
            GoBagItem(id: "clothes", official: true, hasNote: false),
            GoBagItem(id: "blanket", official: true, hasNote: false),
            GoBagItem(id: "shoes", official: false, hasNote: true),
        ]),
        GoBagGroup(id: "personal", symbol: "person.crop.circle", items: [
            GoBagItem(id: "glasses", official: false, hasNote: false),
            GoBagItem(id: "hearing", official: false, hasNote: false),
            GoBagItem(id: "mobility", official: false, hasNote: false),
            GoBagItem(id: "baby", official: false, hasNote: false),
            GoBagItem(id: "childcard", official: false, hasNote: true),
            GoBagItem(id: "pet", official: false, hasNote: false),
        ], isPersonal: true),
    ]

    /// Items every bag needs (the progress bar counts only these).
    static var essentials: [GoBagItem] {
        groups.filter { !$0.isPersonal }.flatMap(\.items)
    }
}
