import ChessmirrorKit
import Testing

/// The engine's default searches on at most two threads, whatever the machine has: a battery
/// and heat decision (docs/adr/0052, "Not changed"), and each thread's history tables multiply
/// the engine's memory. A machine with more cores must not get more threads by default.
@Test func searchUsesAtMostTwoThreadsByDefault() {
    let threads = EngineService.Configuration().threads
    #expect((1...2).contains(threads), "the default searches on \(threads) threads")
}
