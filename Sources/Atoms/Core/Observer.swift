@usableFromInline
internal enum Observer: Sendable {
    case snapshot(@MainActor (Snapshot) -> Void)
    case change(@MainActor (AtomChange) -> Void)

    init(onUpdate: @escaping @MainActor (Snapshot) -> Void) {
        self = .snapshot(onUpdate)
    }

    var onUpdate: (@MainActor (Snapshot) -> Void)? {
        switch self {
        case .snapshot(let onUpdate):
            onUpdate

        case .change:
            nil
        }
    }

    var onChange: (@MainActor (AtomChange) -> Void)? {
        switch self {
        case .snapshot:
            nil

        case .change(let onChange):
            onChange
        }
    }
}
