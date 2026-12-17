/// A change of one atom in the store, for debugging.
///
/// SeeAlso: ``AtomRoot/observeChanges(_:)``
/// SeeAlso: ``AtomScope/scopedObserveChanges(_:)``
public struct AtomChange {
    /// The atom that changed.
    public let atom: any Atom

    /// What happened to the atom, with the values before and after the change.
    public let event: Event

    /// Creates a change of the given atom, for example to test a custom ``AtomChangePrinter``.
    ///
    /// - Parameters:
    ///   - atom: The atom that changed.
    ///   - event: What happened to the atom.
    public init(atom: any Atom, event: Event) {
        self.atom = atom
        self.event = event
    }

    /// A lifecycle event of an atom, with the values that it carries.
    public enum Event {
        /// The atom was first used and its value was created.
        case initialized(value: Any)

        /// The store wrote a new value for the atom.
        ///
        /// The new value can be equal to the old value.
        case updated(oldValue: Any, newValue: Any, cause: Cause)

        /// The atom is no longer used and its value was removed.
        ///
        /// An atom reports its release after the atoms that it watched and that are
        /// released with it.
        case released(value: Any)
    }

    /// The operation that made the store write a new value for an atom.
    public enum Cause: Hashable, Sendable {
        /// A new value was set through a context.
        case set

        /// The value was modified in place through a context.
        case modify

        /// The atom was refreshed through a context.
        case refresh

        /// The atom was reset through a context.
        case reset

        /// The atom's own producer delivered a new value, for example a task finished
        /// or a publisher sent a value.
        case producer

        /// An atom that this atom watches changed.
        case dependency

        /// A snapshot was restored.
        case restore
    }
}
