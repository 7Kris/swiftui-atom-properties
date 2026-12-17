#if canImport(AppKit)
    import AppKit
    import SwiftUI
    import Testing

    @testable import Atoms

    private struct ChangeTestWatchingView: View {
        @Watch(ChangeTestCounterAtom())
        private var count

        var body: some View {
            Text(count.description)
        }
    }

    @MainActor
    struct AtomChangeModifierTests {
        func render(_ view: some View) {
            let hostingView = NSHostingView(rootView: view)
            hostingView.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
            hostingView.layoutSubtreeIfNeeded()
        }

        @Test
        func observeChangesReceivesTheChangesOfTheRoot() {
            var log = [String]()

            render(
                AtomRoot {
                    ChangeTestWatchingView()
                }
                .observeChanges { log.append(changeLogEntry($0)) }
            )

            #expect(log == ["ChangeTestCounterAtom() initialized 0"])
        }

        @Test
        func printChangesSendsTheChangesOfTheRootToThePrinter() {
            var log = [String]()

            render(
                AtomRoot {
                    ChangeTestWatchingView()
                }
                .printChanges(AtomChangePrinter { log.append(changeLogEntry($0)) })
            )

            #expect(log == ["ChangeTestCounterAtom() initialized 0"])
        }

        @Test
        func scopedObserveChangesReceivesTheChangesOfTheScope() {
            var log = [String]()

            render(
                AtomRoot {
                    AtomScope {
                        ChangeTestWatchingView()
                    }
                    .scopedObserveChanges { log.append(changeLogEntry($0)) }
                }
            )

            #expect(log == ["ChangeTestCounterAtom() initialized 0"])
        }

        @Test
        func scopedPrintChangesSendsTheChangesOfTheScopeToThePrinter() {
            var log = [String]()

            render(
                AtomRoot {
                    AtomScope {
                        ChangeTestWatchingView()
                    }
                    .scopedPrintChanges(AtomChangePrinter { log.append(changeLogEntry($0)) })
                }
            )

            #expect(log == ["ChangeTestCounterAtom() initialized 0"])
        }
    }
#endif
