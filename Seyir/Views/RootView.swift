import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appModel: AppModel
    @AppStorage(SettingsKeys.hasOnboarded) private var hasOnboarded = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            TabView(selection: $appModel.selectedTab) {
                HomeView()
                    .tag(AppTab.home)
                    .tabItem { Label("Seyir", systemImage: "car.fill") }

                TripListView()
                    .tag(AppTab.history)
                    .tabItem { Label("Geçmiş", systemImage: "list.bullet.rectangle.portrait.fill") }

                StatsView()
                    .tag(AppTab.stats)
                    .tabItem { Label("İstatistik", systemImage: "chart.bar.xaxis") }

                SettingsView()
                    .tag(AppTab.settings)
                    .tabItem { Label("Ayarlar", systemImage: "gearshape.fill") }
            }
            .tint(Theme.accent)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { !hasOnboarded },
                set: { newValue in
                    if !newValue { hasOnboarded = true }
                }
            )
        ) {
            OnboardingView()
                .preferredColorScheme(.dark)
        }
        .sheet(item: $appModel.presentedTrip) { presentation in
            NavigationStack {
                TripDetailView(tripID: presentation.id)
            }
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
            .environmentObject(TripStore.shared)
            .environmentObject(TripRecorder.shared)
        }
    }
}
