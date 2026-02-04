import UIKit
import SwiftUI
import UserNotifications

@main
class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var window: UIWindow?
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        
        // Запрашиваем разрешение на уведомления
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                print("AppDelegate: Notification permission granted")
            } else {
                print("AppDelegate: Notification permission denied: \(error?.localizedDescription ?? "unknown")")
            }
        }
        
        // Инициализация Firebase
        // Раскомментируйте после установки pods:
        // import FirebaseCore
        // FirebaseApp.configure()
        
        // Создание SwiftUI окна
        let contentView = ContentView()
        
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIHostingController(rootView: contentView)
        window?.makeKeyAndVisible()
        
        return true
    }
    
    // Показываем уведомления даже когда приложение открыто
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

struct ContentView: View {
    @StateObject private var authViewModel = AuthViewModel()
    @StateObject private var themeManager = ThemeManager.shared
    @StateObject private var socketService = SocketService.shared
    @State private var incomingCallData: [String: Any]?
    @State private var showCallView = false
    @State private var currentUserId: String?
    
    init() {
        // Инициализируем currentUserId при создании View
        // Это будет обновлено в onAppear, но здесь устанавливаем начальное значение
    }
    
    var body: some View {
        Group {
            switch authViewModel.state {
            case .initial, .loading, .otpSent, .error:
                AuthView()
            case .authenticated(let user):
                HomeView(currentUser: user)
                    .onAppear {
                        // Сохраняем ID текущего пользователя
                        updateCurrentUserId()
                        if let token = ApiService.shared.getToken() {
                            SocketService.shared.connect(token: token)
                        }
                    }
            }
        }
        .preferredColorScheme(themeManager.isDarkMode ? .dark : .light)
        .onReceive(socketService.onIncomingCall) { callData in
            print("ContentView: ✅ Received call via Combine publisher: \(callData)")
            handleIncomingCall(callData)
        }
        .onReceive(authViewModel.$state) { newState in
            // Обновляем currentUserId при изменении состояния авторизации
            if case .authenticated(let user) = newState {
                if currentUserId != user.id {
                    currentUserId = user.id
                    print("ContentView: ✅ Updated currentUserId via Combine: \(user.id)")
                }
            }
        }
        .onAppear {
            // Подписываемся на изменения вручную для отладки
            print("ContentView: onAppear, checking incomingCall: \(socketService.incomingCall != nil ? "set" : "nil")")
            // Получаем currentUserId при появлении
            updateCurrentUserId()
        }
        .fullScreenCover(isPresented: $showCallView) {
            Group {
                if let callData = incomingCallData,
                   let channelName = callData["channelName"] as? String,
                   let callType = callData["type"] as? String {
                    // Получаем currentUserId напрямую из authViewModel.state в момент создания CallView
                    let userId: String? = {
                        // Сначала обновляем currentUserId
                        updateCurrentUserId()
                        
                        // Пытаемся получить из state
                        if case .authenticated(let user) = authViewModel.state {
                            let _ = print("ContentView: Getting userId from authViewModel.state: \(user.id)")
                            return user.id
                        }
                        
                        // Если не получилось из state, пытаемся получить из токена
                        if let userIdFromToken = ApiService.shared.getUserIdFromToken() {
                            let _ = print("ContentView: Getting userId from token: \(userIdFromToken)")
                            return userIdFromToken
                        }
                        
                        // Если не получилось из токена, используем сохраненное значение
                        let _ = print("ContentView: Using saved currentUserId: \(currentUserId ?? "nil")")
                        return currentUserId
                    }()
                    
                    let _ = print("ContentView: Creating CallView with userId: \(userId ?? "nil")")
                    
                    CallView(
                        channelName: channelName,
                        callType: callType,
                        isGroupCall: callData["isGroup"] as? Bool ?? false,
                        participantIds: callData["participants"] as? [String] ?? [],
                        isIncoming: true,
                        fromUserId: callData["from"] as? String,
                        currentUserId: userId
                    )
                    .onDisappear {
                        // Очищаем данные звонка после закрытия экрана
                        incomingCallData = nil
                        socketService.incomingCall = nil
                    }
                } else {
                    // Возвращаем пустой View если данных нет
                    EmptyView()
                }
            }
        }
    }
    
    private func updateCurrentUserId() {
        // Сначала пытаемся получить из authViewModel.state
        if case .authenticated(let user) = authViewModel.state {
            if currentUserId != user.id {
                currentUserId = user.id
                print("ContentView: Updated currentUserId from authViewModel.state: \(user.id)")
            }
            return
        }
        
        // Если authViewModel.state не authenticated, пытаемся получить из токена
        if let userIdFromToken = ApiService.shared.getUserIdFromToken() {
            if currentUserId != userIdFromToken {
                currentUserId = userIdFromToken
                print("ContentView: Updated currentUserId from token: \(userIdFromToken)")
            }
        } else {
            print("ContentView: ⚠️ Could not get userId from token or authViewModel.state")
        }
    }
    
    private func handleIncomingCall(_ callData: [String: Any]) {
        print("ContentView: Handling incoming call: \(callData)")
        // Обновляем currentUserId перед обработкой звонка
        updateCurrentUserId()
        let userId = currentUserId
        print("ContentView: Current userId after update: \(userId ?? "nil")")
        
        // Проверяем authViewModel.state напрямую для дополнительной синхронизации
        if case .authenticated(let user) = authViewModel.state {
            if currentUserId != user.id {
                currentUserId = user.id
                print("ContentView: Force updated currentUserId from authViewModel.state to: \(user.id)")
            }
        } else if currentUserId == nil {
            // Если currentUserId все еще nil, пытаемся получить из токена
            if let userIdFromToken = ApiService.shared.getUserIdFromToken() {
                currentUserId = userIdFromToken
                print("ContentView: Set currentUserId from token as fallback: \(userIdFromToken)")
            }
        }
        
        // Показываем локальное уведомление
        let content = UNMutableNotificationContent()
        content.title = "Входящий звонок"
        if let callType = callData["type"] as? String {
            content.body = callType == "video" ? "Входящий видеозвонок" : "Входящий аудиозвонок"
        } else {
            content.body = "Входящий звонок"
        }
        content.sound = .default
        content.categoryIdentifier = "INCOMING_CALL"
        
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("ContentView: Error showing notification: \(error)")
            }
        }
        
        // Показываем экран звонка только если его еще нет
        if !showCallView {
            incomingCallData = callData
            showCallView = true
            print("ContentView: Showing call view with currentUserId: \(userId ?? "nil")")
        }
    }
}
