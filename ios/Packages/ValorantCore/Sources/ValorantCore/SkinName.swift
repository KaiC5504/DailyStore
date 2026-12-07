/// A skin's display name as collection and weapon, for two-line layouts. The catalog
/// only carries the full name, so the weapon is read off its last word.
public struct SkinName: Equatable, Sendable {
    public let collection: String
    public let weapon: String

    init(collection: String, weapon: String) {
        self.collection = collection
        self.weapon = weapon
    }

    public init(_ fullName: String) {
        let words = fullName.split(whereSeparator: \.isWhitespace).map(String.init)
        let name = words.joined(separator: " ")
        guard let last = words.last, Self.guns.contains(last) else {
            self.init(collection: name, weapon: "Melee")
            return
        }
        if words.count == 1 {
            self.init(collection: name, weapon: "")
        } else {
            self.init(collection: words.dropLast().joined(separator: " "), weapon: last)
        }
    }

    private static let guns: Set<String> = [
        "Classic", "Shorty", "Frenzy", "Ghost", "Sheriff", "Bandit", "Stinger", "Spectre", "Bucky", "Judge",
        "Bulldog", "Guardian", "Phantom", "Vandal", "Marshal", "Outlaw", "Operator", "Ares", "Odin",
    ]
}
