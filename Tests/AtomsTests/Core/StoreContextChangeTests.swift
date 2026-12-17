import Testing

@testable import Atoms

struct ChangeTestCounterAtom: StateAtom, Hashable {
    func defaultValue(context: Context) -> Int {
        0
    }
}

struct ChangeTestDoubledAtom: ValueAtom, Hashable {
    func value(context: Context) -> Int {
        context.watch(ChangeTestCounterAtom()) * 2
    }
}

struct ChangeTestFetchAtom: TaskAtom, Hashable {
    func value(context: Context) async -> Int {
        1
    }
}

struct ChangeTestPhaseAtom: AsyncPhaseAtom, Hashable {
    func value(context: Context) async throws -> Int {
        1
    }
}

func changeLogEntry(_ change: AtomChange) -> String {
    switch change.event {
    case .initialized(let value):
        "\(change.atom) initialized \(value)"

    case .updated(let oldValue, let newValue, let cause):
        "\(change.atom) updated \(oldValue) -> \(newValue) \(cause)"

    case .released(let value):
        "\(change.atom) released \(value)"
    }
}

func updateCause(of change: AtomChange) -> AtomChange.Cause? {
    guard case .updated(_, _, let cause) = change.event else {
        return nil
    }
    return cause
}

@MainActor
struct StoreContextChangeTests {
    let rootScopeToken = ScopeKey.Token()
    let subscriberState = SubscriberState()

    var subscriber: Subscriber {
        Subscriber(subscriberState)
    }

    func rootContext(observers: [Observer]) -> StoreContext {
        .root(
            store: AtomStore(),
            scopeKey: rootScopeToken.key,
            observers: observers,
            overrideContainer: OverrideContainer()
        )
    }

    @Test
    func setModifyAndResetSendUpdatedWithTheirCause() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])
        let atom = ChangeTestCounterAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        log.removeAll()

        context.set(1, for: atom)
        context.modify(atom) { $0 += 4 }
        context.reset(atom)

        #expect(
            log == [
                "ChangeTestCounterAtom() updated 0 -> 1 set",
                "ChangeTestCounterAtom() updated 1 -> 5 modify",
                "ChangeTestCounterAtom() updated 5 -> 0 reset",
            ]
        )
    }

    @Test
    func setOfAnEqualValueStillSendsUpdated() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])
        let atom = ChangeTestCounterAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        log.removeAll()
        context.set(0, for: atom)

        #expect(log == ["ChangeTestCounterAtom() updated 0 -> 0 set"])
    }

    @Test
    func setOfAnAtomThatIsNotInTheStoreSendsNothing() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])

        context.set(1, for: ChangeTestCounterAtom())

        #expect(log.isEmpty)
    }

    @Test
    func dependentAtomSendsUpdatedWithDependencyCause() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])

        _ = context.watch(ChangeTestDoubledAtom(), subscriber: subscriber, subscription: Subscription())
        log.removeAll()
        context.set(3, for: ChangeTestCounterAtom())

        #expect(
            log == [
                "ChangeTestCounterAtom() updated 0 -> 3 set",
                "ChangeTestDoubledAtom() updated 0 -> 6 dependency",
            ]
        )
    }

    @Test
    func refreshSendsUpdatedWithRefreshCause() async {
        var causes = [AtomChange.Cause]()
        let context = rootContext(observers: [
            .change { change in
                if let cause = updateCause(of: change) {
                    causes.append(cause)
                }
            }
        ])
        let atom = ChangeTestFetchAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        _ = await context.refresh(atom)

        #expect(causes == [.refresh])
    }

    @Test(.timeLimit(.minutes(1)))
    func producerUpdateSendsUpdatedWithProducerCause() async {
        var causes = [AtomChange.Cause]()

        await withCheckedContinuation { continuation in
            let context = rootContext(observers: [
                .change { change in
                    guard let cause = updateCause(of: change) else {
                        return
                    }
                    causes.append(cause)
                    continuation.resume()
                }
            ])
            _ = context.watch(ChangeTestPhaseAtom(), subscriber: subscriber, subscription: Subscription())
        }

        #expect(causes == [.producer])
    }

    @Test
    func snapshotObserverStillReceivesSnapshots() {
        var snapshotCount = 0
        let context = rootContext(observers: [Observer { _ in snapshotCount += 1 }])
        let atom = ChangeTestCounterAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        context.set(1, for: atom)

        #expect(snapshotCount == 2)
    }

    @Test
    func readOfAnAtomThatIsNotWatchedSendsInitializedThenReleased() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])

        _ = context.read(ChangeTestCounterAtom())

        #expect(
            log == [
                "ChangeTestCounterAtom() initialized 0",
                "ChangeTestCounterAtom() released 0",
            ]
        )
    }

    @Test
    func watchSendsInitializedForTheDependencyFirst() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])

        _ = context.watch(ChangeTestDoubledAtom(), subscriber: subscriber, subscription: Subscription())

        #expect(
            log == [
                "ChangeTestCounterAtom() initialized 0",
                "ChangeTestDoubledAtom() initialized 0",
            ]
        )
    }

    @Test
    func unwatchSendsReleasedForTheDependencyThenTheAtom() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])
        let atom = ChangeTestDoubledAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        log.removeAll()
        context.unwatch(atom, subscriber: subscriber)

        #expect(
            log == [
                "ChangeTestCounterAtom() released 0",
                "ChangeTestDoubledAtom() released 0",
            ]
        )
    }

    @Test
    func restoreSendsUpdatedWithRestoreCause() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])
        let atom = ChangeTestCounterAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        context.set(1, for: atom)
        let snapshot = context.snapshot()
        context.set(2, for: atom)
        log.removeAll()
        context.restore(snapshot)

        #expect(log == ["ChangeTestCounterAtom() updated 2 -> 1 restore"])
    }

    @Test
    func restoreOfAnAtomThatIsNotInTheStoreSendsInitialized() {
        var log = [String]()
        let context = rootContext(observers: [.change { log.append(changeLogEntry($0)) }])
        let atom = ChangeTestCounterAtom()

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        let snapshot = context.snapshot()
        context.unwatch(atom, subscriber: subscriber)
        log.removeAll()
        context.restore(snapshot)

        #expect(
            log == [
                "ChangeTestCounterAtom() initialized 0",
                "ChangeTestCounterAtom() released 0",
            ]
        )
    }

    @Test
    func scopedObserverReceivesOnlyTheChangesOfItsScope() {
        var rootLog = [String]()
        var scopedLog = [String]()
        let scopeToken = ScopeKey.Token()
        let atom = ChangeTestCounterAtom()
        let context = rootContext(observers: [.change { rootLog.append(changeLogEntry($0)) }])
        let scopedContext = context.scoped(
            scopeID: ScopeID(DefaultScopeID()),
            scopeKey: scopeToken.key,
            observers: [.change { scopedLog.append(changeLogEntry($0)) }],
            overrideContainer: OverrideContainer().addingOverride(for: atom) { _ in 100 }
        )

        _ = scopedContext.watch(atom, subscriber: subscriber, subscription: Subscription())
        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())

        #expect(scopedLog == ["ChangeTestCounterAtom() initialized 100"])
        #expect(
            rootLog == [
                "ChangeTestCounterAtom() initialized 100",
                "ChangeTestCounterAtom() initialized 0",
            ]
        )
    }

    @Test
    func observerThatWatchesAnAtomAgainOnItsReleaseKeepsTheDependency() {
        let store = AtomStore()
        let plainContext = StoreContext.root(store: store, scopeKey: rootScopeToken.key)
        let secondSubscriberState = SubscriberState()
        let atom = ChangeTestDoubledAtom()
        var didWatchAgain = false
        let context = StoreContext.root(
            store: store,
            scopeKey: rootScopeToken.key,
            observers: [
                .change { change in
                    guard case .released = change.event, change.atom is ChangeTestDoubledAtom, !didWatchAgain else {
                        return
                    }

                    didWatchAgain = true
                    _ = plainContext.watch(atom, subscriber: Subscriber(secondSubscriberState), subscription: Subscription())
                }
            ],
            overrideContainer: OverrideContainer()
        )

        _ = context.watch(atom, subscriber: subscriber, subscription: Subscription())
        context.unwatch(atom, subscriber: subscriber)
        plainContext.set(3, for: ChangeTestCounterAtom())

        #expect(plainContext.read(atom) == 6)
    }
}
