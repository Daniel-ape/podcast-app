import AppIntents

/// Knapparna i widgeten. De körs i appen (AudioPlaybackIntent), som styr spelaren direkt,
/// även när appen inte är öppen. Appen kopplar in hanteraren när den startar.
enum WidgetActions {
    @MainActor static var handler: ((String) async -> Void)?
}

struct WidgetPlayPauseIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Spela eller pausa"
    static var openAppWhenRun = false

    init() {}

    func perform() async throws -> some IntentResult {
        await WidgetActions.handler?("toggle")
        return .result()
    }
}

struct WidgetSkipIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Hoppa"
    static var openAppWhenRun = false

    @Parameter(title: "Sekunder") var seconds: Int

    init() { seconds = 30 }
    init(seconds: Int) { self.seconds = seconds }

    func perform() async throws -> some IntentResult {
        await WidgetActions.handler?("skip:\(seconds)")
        return .result()
    }
}
