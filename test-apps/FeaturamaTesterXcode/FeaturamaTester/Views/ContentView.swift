import SwiftUI
import FeaturamaSdk

struct ContentView: View {
    @EnvironmentObject var config: Config
    @Environment(\.colorScheme) private var colorScheme
    @State private var showFeaturama = false
    @State private var showSupport = false
    @State private var unreadCount = 0
    @AppStorage("tester_is_paying") private var isPaying = false

    static let accent = Color(red: 0.0, green: 0.8, blue: 0.65)

    private var isDark: Bool { colorScheme == .dark }

    private var mintTheme: FeaturamaThemeOverrides {
        FeaturamaThemeOverrides(
            background: isDark ? Color(red: 0.0, green: 0.102, blue: 0.063) : Color(red: 0.94, green: 1.0, blue: 0.976),
            card: isDark ? Color(red: 0.039, green: 0.176, blue: 0.114) : Color(red: 0.878, green: 1.0, blue: 0.953),
            secondary: isDark ? Color(red: 0.082, green: 0.239, blue: 0.165) : Color(red: 0.816, green: 1.0, blue: 0.929),
            accentLight: isDark ? Color(red: 0.082, green: 0.239, blue: 0.165) : Color(red: 0.784, green: 0.969, blue: 0.91),
            accentForeground: .white,
            border: isDark ? Color(red: 0.110, green: 0.290, blue: 0.208) : Color(red: 0.604, green: 0.878, blue: 0.784),
            borderAccent: Color(red: 0.0, green: 0.8, blue: 0.65),
            gray100: isDark ? Color(red: 0.039, green: 0.176, blue: 0.114) : Color(red: 0.784, green: 0.969, blue: 0.91)
        )
    }

    var body: some View {
        if config.isConfigured {
            NavigationStack {
                VStack(spacing: 16) {
                    Button("Feature Requests") {
                        showFeaturama = true
                    }
                    Button("Support") {
                        showSupport = true
                    }
                    Text("Unread: \(unreadCount)")
                        .foregroundStyle(.secondary)
                    Toggle("Paying user", isOn: $isPaying)
                        .fixedSize()
                        .onChange(of: isPaying) {
                            FeaturamaSdk.identify(
                                isPaying: isPaying, plan: isPaying ? "yearly" : nil,
                                attributes: ["source": "tester"], clearing: isPaying ? [] : [.plan]
                            )
                        }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Self.accent)
                .task(id: showSupport || showFeaturama) {
                    unreadCount = (try? await FeaturamaSdk.getUnreadSupportCount()) ?? 0
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .toolbar {
                    ToolbarItem(placement: .automatic) {
                        NavigationLink {
                            SettingsView()
                        } label: {
                            Image(systemName: "gear")
                                .font(.system(size: 20))
                        }
                    }
                }
                .sheet(isPresented: $showFeaturama) {
                    FeaturamaView(
                        accentColor: Self.accent,
                        theme: mintTheme,
                        onClose: { showFeaturama = false }
                    )
                }
                .sheet(isPresented: $showSupport) {
                    FeaturamaSupportView(accentColor: Self.accent, theme: mintTheme)
                }
            }
        } else {
            NavigationStack {
                VStack(spacing: 16) {
                    Text("Please configure your API key")
                        .foregroundStyle(.secondary)
                    NavigationLink("Open Settings") {
                        SettingsView()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .navigationTitle("Featurama Tester")
            }
        }
    }
}
