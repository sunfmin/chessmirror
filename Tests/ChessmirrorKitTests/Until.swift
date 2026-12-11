/// Waits, yielding, until `condition` holds: for what the code under test does on a task, an
/// actor or a queue of its own, which the test has no event to await.
///
/// The deadline does not bound how soon that happens. Alone these waits take milliseconds; with
/// the whole suite running side by side in a debug build on a busy host they have taken over
/// 12 s, and slimfit's mutant run checks the unmutated tree exactly so. The deadline only keeps
/// a regression from hanging the run, so it sits far above any loaded run, and what fails is
/// the test's own expectation after the wait. A test whose time limit is cancelled stops too.
func until(
    isolation: isolated (any Actor)? = #isolation,
    _ condition: () async -> Bool
) async {
    let deadline = ContinuousClock.now + .seconds(60)
    while !(await condition()), !Task.isCancelled, ContinuousClock.now < deadline {
        await Task.yield()
    }
}
