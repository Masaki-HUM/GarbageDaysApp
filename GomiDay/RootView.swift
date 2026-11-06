import SwiftUI

enum Tab: CaseIterable {
    case home, calendar, settings

    var title: String {
        switch self {
        case .home: "ホーム"
        case .calendar: "カレンダー"
        case .settings: "設定"
        }
    }

    var glyph: LineGlyph {
        switch self {
        case .home: .home
        case .calendar: .calendar
        case .settings: .sliders
        }
    }
}

enum Route: Hashable {
    case newSchedule
    case editSchedule(UUID)
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: Tab = .home
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch tab {
                case .home: HomeView()
                case .calendar: CalendarView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Palette.ground)
            .safeAreaInset(edge: .bottom, spacing: 0) { TabBar(selection: $tab) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .newSchedule:
                    RegisterView(editing: nil)
                case .editSchedule(let id):
                    RegisterView(editing: store.state.schedules.first { $0.id == id })
                }
            }
        }
        .tint(Palette.ink)
        .task {
            #if DEBUG
            // Screenshot hooks: `-screen calendar|settings|register|edit|kind|kindEdit|bulk|crop` opens that screen.
            if let screen = UserDefaults.standard.string(forKey: "screen") {
                switch screen {
                case "calendar": tab = .calendar
                case "settings", "kind", "kindEdit", "bulk", "crop": tab = .settings
                case "register": path = [.newSchedule]
                case "edit":
                    if let last = store.state.schedules.last {
                        path = [.editSchedule(last.id)]
                    }
                default: break
                }
                return
            }
            #endif
            if store.state.notificationsOn {
                _ = await Reminders.requestAuthorization()
            }
            Reminders.reschedule(for: store.state)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Reminders.reschedule(for: store.state) }
        }
    }
}

struct TabBar: View {
    @Binding var selection: Tab

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Tab.allCases, id: \.self) { tab in
                let on = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 2) {
                        LineIcon(glyph: tab.glyph, size: 26, color: on ? Palette.ink : Palette.sub,
                                 knockout: on ? Palette.mintLight : Palette.ground)
                        Text(tab.title)
                            .font(.maru(12, on ? .bold : .medium))
                    }
                    .foregroundStyle(on ? Palette.ink : Palette.sub)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(on ? Palette.mintLight : .clear, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Palette.ground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.line).frame(height: 1)
        }
    }
}

/// Keeps the edge swipe-back gesture working while the navigation bar is hidden.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
