import Testing

/// Entry point for scripts/test.sh, which builds the app's sources and Tests/ into one runner
/// without SwiftPM. It runs every @Test and exits non-zero when any fails.
@main struct TestMain {
    static func main() async {
        await Testing.__swiftPMEntryPoint() as Never
    }
}
