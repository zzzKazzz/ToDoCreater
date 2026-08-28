import SwiftUI

struct RootView: View {
    @EnvironmentObject private var auth: AuthViewModel

    var body: some View {
        Group {
            if let user = auth.user {
                MainTabView(uid: user.uid)
            } else {
                SignInView()
            }
        }
    }
}

struct MainTabView: View {
    let uid: String
    @Environment(\.scenePhase) private var scenePhase
    @State private var todayKey = JST.dateString()

    var body: some View {
        DayTabs(uid: uid, today: todayKey)
            .id(todayKey)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    todayKey = JST.dateString()
                }
            }
    }
}

private struct DayTabs: View {
    let uid: String
    let today: String
    @StateObject private var todayStore: DayStore
    @StateObject private var tomorrowStore: DayStore

    init(uid: String, today: String) {
        self.uid = uid
        self.today = today
        _todayStore = StateObject(wrappedValue: DayStore(uid: uid, date: today))
        _tomorrowStore = StateObject(
            wrappedValue: DayStore(uid: uid, date: JST.nextDay(from: today))
        )
    }

    var body: some View {
        TabView {
            TodayView(store: todayStore)
                .tabItem {
                    Label("今日", systemImage: "checkmark.circle")
                }

            TomorrowView(store: tomorrowStore)
                .tabItem {
                    Label("明日", systemImage: "tray")
                }
        }
    }
}
