import SwiftUI
import FeaturamaSdk

@main
struct FeaturamaTesterApp: App {
    @UIApplicationDelegateAdaptor(FeaturamaAppDelegate.self) private var appDelegate
    @StateObject private var config: Config

    init() {
        let config = Config()
        _config = StateObject(wrappedValue: config)
        Self.configureSdk(config)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(config)
                .featuramaNotificationHandler(accentColor: ContentView.accent)
                .onChange(of: config.apiKey) {
                    Self.configureSdk(config)
                }
                .onChange(of: config.baseUrl) {
                    Self.configureSdk(config)
                }
        }
    }

    private static func configureSdk(_ config: Config) {
        guard config.isConfigured, let url = URL(string: config.baseUrl) else { return }
        try? FeaturamaSdk.configure(apiKey: config.apiKey, baseURL: url)
    }
}
