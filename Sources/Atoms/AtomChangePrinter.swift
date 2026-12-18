/// Prints atom changes for debugging.
///
/// Pass a printer to ``AtomRoot/printChanges(_:)`` or ``AtomScope/scopedPrintChanges(_:)``.
/// Printing occurs only in `DEBUG` builds.
///
/// ```swift
/// extension AtomChangePrinter {
///     static var atomOnly: Self {
///         Self { change in
///             print(change.atom)
///         }
///     }
/// }
/// ```
public struct AtomChangePrinter: Sendable {
    private let onChange: @MainActor (AtomChange) -> Void

    /// Creates a printer that prints each change with the given closure.
    ///
    /// The closure runs synchronously while the store handles the change. Do not change
    /// an atom inside it.
    ///
    /// - Parameter printChange: A closure that prints a change.
    public init(printChange: @escaping @MainActor (AtomChange) -> Void) {
        self.onChange = printChange
    }

    /// A printer that prints the atom, the event, and a diff of the old value and the
    /// new value in the format of the standard library's `dump`.
    ///
    /// The value of an initialized atom is cut after 30 items.
    public static var dump: Self {
        dump()
    }

    /// A printer that prints as ``dump`` does, with the given options.
    ///
    /// ```swift
    /// AtomRoot {
    ///     ContentView()
    /// }
    /// .printChanges(.dump(initializedValueMaxItems: 100, skipsUnchangedUpdates: true))
    /// ```
    ///
    /// - Parameters:
    ///   - initializedValueMaxItems: The number of items after which the value of an
    ///                               initialized atom is cut.
    ///   - skipsUnchangedUpdates: A Boolean value that indicates whether to skip an update
    ///                            whose old value and new value have the same dump. Note
    ///                            that this skips every update of an atom that keeps
    ///                            the same object instance, such as ``ObservableObjectAtom``.
    ///
    /// - Returns: A printer with the given options.
    public static func dump(
        initializedValueMaxItems: Int = defaultInitializedValueMaxItems,
        skipsUnchangedUpdates: Bool = false
    ) -> Self {
        dump(
            initializedValueMaxItems: initializedValueMaxItems,
            skipsUnchangedUpdates: skipsUnchangedUpdates
        ) { print($0) }
    }

    /// Prints the given change.
    ///
    /// - Parameter change: A change to print.
    @MainActor
    public func printChange(_ change: AtomChange) {
        onChange(change)
    }
}

internal extension AtomChangePrinter {
    // A large initial value must not flood the console. A diff is already collapsed.
    @usableFromInline
    static let defaultInitializedValueMaxItems = 30

    static func dump(
        initializedValueMaxItems: Int = defaultInitializedValueMaxItems,
        skipsUnchangedUpdates: Bool = false,
        output: @escaping @MainActor (String) -> Void
    ) -> Self {
        Self { change in
            let description = description(
                of: change,
                initializedValueMaxItems: initializedValueMaxItems,
                skipsUnchangedUpdates: skipsUnchangedUpdates
            )

            if let description {
                output(description)
            }
        }
    }

    var observer: Observer? {
        #if DEBUG
            return .change(onChange)
        #else
            return nil
        #endif
    }

    static func description(
        of change: AtomChange,
        initializedValueMaxItems: Int = defaultInitializedValueMaxItems,
        skipsUnchangedUpdates: Bool = false
    ) -> String? {
        let atom = String(describing: change.atom)

        switch change.event {
        case .initialized(let value):
            return "\(atom): initialized\n\(ValueDump.description(of: value, maxItems: initializedValueMaxItems))"

        case .updated(let oldValue, let newValue, let cause):
            let header = "\(atom): updated (\(cause))"

            guard let diff = ValueDump.diff(from: oldValue, to: newValue) else {
                return skipsUnchangedUpdates ? nil : "\(header)\n  (No changes)"
            }

            return "\(header)\n\(diff)"

        case .released:
            return "\(atom): released"
        }
    }
}
