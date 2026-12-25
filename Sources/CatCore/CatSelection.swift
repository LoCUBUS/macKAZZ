import Foundation

public struct CatSelection {
    public private(set) var enabled: Set<CatKind>
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Set(CatKind.allCases.filter { kind in
            let key = "catEnabled.\(kind.rawValue)"
            return defaults.object(forKey: key) == nil ? kind != .cooky : defaults.bool(forKey: key)
        })
    }

    public mutating func setEnabled(_ isEnabled: Bool, for kind: CatKind) {
        if isEnabled {
            enabled.insert(kind)
        } else {
            enabled.remove(kind)
        }
        defaults.set(isEnabled, forKey: "catEnabled.\(kind.rawValue)")
    }
}
