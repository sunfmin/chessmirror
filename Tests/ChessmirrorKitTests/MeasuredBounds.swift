import Foundation

/// Whether a bound on the clock or on the footprint says anything about the code in this run.
///
/// The gate's run (scripts/test.sh) is release, with the footprint checks alone, and holds every
/// such bound. slimfit's mutant run (`SLIMFIT_MUTANT` set) is debug, every test side by side, at
/// background priority: there a wall-clock bound measures the host's load and a footprint counts
/// the tests next door, so a test failing on one fails with no mutant at all and stops the run
/// before any mutant is tested (`slimfit help mutants-scope`, "a test kept out of mutant runs").
/// Such a bound is checked only where it binds; what the test asserts besides is checked always.
enum MeasuredBounds {
    static var bind: Bool { ProcessInfo.processInfo.environment["SLIMFIT_MUTANT"] == nil }
}
