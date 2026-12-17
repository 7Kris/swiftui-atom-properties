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
        Self { change in
            print(description(of: change))
        }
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
    static let initializedValueMaxItems = 30

    var observer: Observer? {
        #if DEBUG
            return .change(onChange)
        #else
            return nil
        #endif
    }

    static func description(of change: AtomChange) -> String {
        let atom = String(describing: change.atom)

        switch change.event {
        case .initialized(let value):
            return "\(atom): initialized\n\(ValueDump.description(of: value, maxItems: initializedValueMaxItems))"

        case .updated(let oldValue, let newValue, let cause):
            let diff = ValueDump.diff(from: oldValue, to: newValue) ?? "  (No changes)"
            return "\(atom): updated (\(cause))\n\(diff)"

        case .released:
            return "\(atom): released"
        }
    }
}
