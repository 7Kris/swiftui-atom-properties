import Testing

@testable import Atoms

struct ValueDumpTestUser {
    var id: Int
    var name: String
}

struct ValueDumpTests {
    @Test
    func descriptionIndentsEachLine() {
        #expect(ValueDump.description(of: 1) == "  - 1")
    }

    @Test
    func descriptionStopsAfterTheMaximumItemCount() {
        let expected = [
            "  ▿ 100 elements",
            "    - 0",
            "    - 1",
            "    - 2",
            "    - 3",
            "      (96 more children)",
        ].joined(separator: "\n")

        #expect(ValueDump.description(of: Array(0..<100), maxItems: 5) == expected)
    }

    @Test
    func diffOfScalars() {
        #expect(ValueDump.diff(from: 1, to: 2) == "- - 1\n+ - 2")
    }

    @Test
    func diffIsNilWhenDumpsAreEqual() {
        #expect(ValueDump.diff(from: [1, 2], to: [1, 2]) == nil)
    }

    @Test
    func diffOfStructShowsChangedProperty() {
        let old = ValueDumpTestUser(id: 3, name: "Ann")
        let new = ValueDumpTestUser(id: 3, name: "Bob")
        let expected = [
            "  ▿ AtomsTests.ValueDumpTestUser",
            "    - id: 3",
            "-   - name: \"Ann\"",
            "+   - name: \"Bob\"",
        ].joined(separator: "\n")

        #expect(ValueDump.diff(from: old, to: new) == expected)
    }

    @Test
    func diffKeepsTwoContextLinesAndCollapsesTheRest() {
        let old = Array(0..<10)
        let new = old.map { $0 == 5 ? 50 : $0 }
        let expected = [
            "  …",
            "    - 3",
            "    - 4",
            "-   - 5",
            "+   - 50",
            "    - 6",
            "    - 7",
            "  …",
        ].joined(separator: "\n")

        #expect(ValueDump.diff(from: old, to: new) == expected)
    }
}
