import Atoms
import Testing

@MainActor
struct AtomChangePublicAPITests {
    @Test
    func customPrinterCanBeTestedWithAChangeMadeByTheCaller() {
        var received = [String]()
        let printer = AtomChangePrinter { received.append(changeLogEntry($0)) }
        let change = AtomChange(
            atom: ChangeTestCounterAtom(),
            event: .updated(oldValue: 0, newValue: 1, cause: .set)
        )

        printer.printChange(change)

        #expect(received == ["ChangeTestCounterAtom() updated 0 -> 1 set"])
    }
}
