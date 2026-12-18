import Testing

@testable import Atoms

struct ChangeTestUserAtom: ValueAtom, Hashable {
    let id: Int

    func value(context: Context) -> Int {
        id
    }
}

final class ChangeTestObject {}

@MainActor
struct AtomChangePrinterTests {
    @Test
    func initializedShowsTheAtomWithItsParametersAndTheValue() {
        let change = AtomChange(atom: ChangeTestUserAtom(id: 3), event: .initialized(value: 3))

        #expect(AtomChangePrinter.description(of: change) == "ChangeTestUserAtom(id: 3): initialized\n  - 3")
    }

    @Test
    func initializedLimitsTheDumpOfALargeValue() {
        let change = AtomChange(atom: ChangeTestCounterAtom(), event: .initialized(value: Array(0..<100)))
        let expected =
            ["ChangeTestCounterAtom(): initialized", "  ▿ 100 elements"]
            + (0..<29).map { "    - \($0)" }
            + ["      (71 more children)"]

        #expect(AtomChangePrinter.description(of: change) == expected.joined(separator: "\n"))
    }

    @Test
    func dumpPrinterLimitsTheInitialValueToTheGivenItemCount() {
        var output = [String]()
        let printer = AtomChangePrinter.dump(initializedValueMaxItems: 5) { output.append($0) }
        let expected =
            ["ChangeTestCounterAtom(): initialized", "  ▿ 100 elements"]
            + (0..<4).map { "    - \($0)" }
            + ["      (96 more children)"]

        printer.printChange(AtomChange(atom: ChangeTestCounterAtom(), event: .initialized(value: Array(0..<100))))

        #expect(output == [expected.joined(separator: "\n")])
    }

    @Test
    func updatedShowsTheCauseAndTheDiff() {
        let change = AtomChange(
            atom: ChangeTestCounterAtom(),
            event: .updated(oldValue: 0, newValue: 1, cause: .set)
        )

        #expect(AtomChangePrinter.description(of: change) == "ChangeTestCounterAtom(): updated (set)\n- - 0\n+ - 1")
    }

    @Test
    func updatedWithEqualDumpsShowsNoChanges() {
        let object = ChangeTestObject()
        let change = AtomChange(
            atom: ChangeTestCounterAtom(),
            event: .updated(oldValue: object, newValue: object, cause: .producer)
        )

        #expect(AtomChangePrinter.description(of: change) == "ChangeTestCounterAtom(): updated (producer)\n  (No changes)")
    }

    @Test
    func dumpPrinterSkipsAnUpdateWithNoChangesWhenAsked() {
        var output = [String]()
        let printer = AtomChangePrinter.dump(skipsUnchangedUpdates: true) { output.append($0) }
        let object = ChangeTestObject()

        printer.printChange(
            AtomChange(
                atom: ChangeTestCounterAtom(),
                event: .updated(oldValue: object, newValue: object, cause: .producer)
            )
        )

        #expect(output.isEmpty)
    }

    @Test
    func dumpPrinterThatSkipsUnchangedUpdatesStillPrintsAChangedUpdate() {
        var output = [String]()
        let printer = AtomChangePrinter.dump(skipsUnchangedUpdates: true) { output.append($0) }

        printer.printChange(
            AtomChange(
                atom: ChangeTestCounterAtom(),
                event: .updated(oldValue: 0, newValue: 1, cause: .set)
            )
        )

        #expect(output == ["ChangeTestCounterAtom(): updated (set)\n- - 0\n+ - 1"])
    }

    @Test
    func releasedShowsOnlyTheHeader() {
        let change = AtomChange(atom: ChangeTestCounterAtom(), event: .released(value: 0))

        #expect(AtomChangePrinter.description(of: change) == "ChangeTestCounterAtom(): released")
    }

    @Test
    func customPrinterReceivesTheChange() {
        var received = [String]()
        let printer = AtomChangePrinter { received.append(changeLogEntry($0)) }

        printer.printChange(AtomChange(atom: ChangeTestCounterAtom(), event: .released(value: 0)))

        #expect(received == ["ChangeTestCounterAtom() released 0"])
    }

    @Test
    func observerSendsChangesToThePrinter() {
        var received = [String]()
        let printer = AtomChangePrinter { received.append(changeLogEntry($0)) }
        let context = StoreContext.root(
            store: AtomStore(),
            scopeKey: ScopeKey.Token().key,
            observers: [printer.observer].compactMap { $0 },
            overrideContainer: OverrideContainer()
        )

        _ = context.read(ChangeTestCounterAtom())

        #expect(
            received == [
                "ChangeTestCounterAtom() initialized 0",
                "ChangeTestCounterAtom() released 0",
            ]
        )
    }
}
