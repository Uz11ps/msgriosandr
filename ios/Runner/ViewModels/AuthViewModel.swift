import Foundation
import Combine

enum AuthState {
    case initial
    case loading
    case otpSent(String) // phoneNumber
    case authenticated(UserModel)
    case error(String)
}

class AuthViewModel: ObservableObject {
    @Published var state: AuthState = .initial
    @Published var phoneNumber: String = ""
    @Published var otpCode: String = ""
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var displayName: String = ""
    @Published var isEmailAuth: Bool = false
    @Published var isRegister: Bool = false
    
    private let apiService = ApiService.shared
    private var cancellables = Set<AnyCancellable>()
    
    func sendOtp() {
        guard !phoneNumber.isEmpty else {
            state = .error("Введите номер телефона")
            return
        }
        
        state = .loading
        
        Task {
            do {
                var normalizedPhone = phoneNumber.trimmingCharacters(in: .whitespaces)
                if !normalizedPhone.hasPrefix("+") {
                    if normalizedPhone.hasPrefix("7") {
                        normalizedPhone = "+\(normalizedPhone)"
                    } else if normalizedPhone.hasPrefix("8") {
                        normalizedPhone = "+7\(normalizedPhone.dropFirst())"
                    } else {
                        normalizedPhone = "+\(normalizedPhone)"
                    }
                }
                
                let result = try await apiService.sendOtp(phoneNumber: normalizedPhone)
                
                if result["success"] as? Bool == true {
                    await MainActor.run {
                        state = .otpSent(normalizedPhone)
                    }
                } else {
                    await MainActor.run {
                        let message = result["message"] as? String ?? "Ошибка отправки кода"
                        state = .error(message)
                    }
                }
            } catch {
                await MainActor.run {
                    state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    func verifyOtp(displayName: String? = nil) {
        guard !otpCode.isEmpty else {
            state = .error("Введите код из SMS")
            return
        }
        
        guard case .otpSent(let phone) = state else {
            state = .error("Сначала отправьте код")
            return
        }
        
        state = .loading
        
        Task {
            do {
                let result: [String: Any]
                
                if let displayName = displayName, !displayName.isEmpty {
                    result = try await apiService.registerPhone(phoneNumber: phone, code: otpCode, displayName: displayName)
                } else {
                    result = try await apiService.verifyOtp(phoneNumber: phone, code: otpCode)
                }
                
                if result["success"] as? Bool == true {
                    // Сохраняем токен если он есть в ответе
                    if let token = result["token"] as? String {
                        apiService.setToken(token)
                        print("AuthViewModel: Token saved: \(token.prefix(20))...")
                    }
                    
                    if let userData = result["user"] as? [String: Any],
                       let jsonData = try? JSONSerialization.data(withJSONObject: userData),
                       let user = try? JSONDecoder().decode(UserModel.self, from: jsonData) {
                        await MainActor.run {
                            state = .authenticated(user)
                            // Подключаемся к Socket.IO после успешной авторизации
                            if let token = apiService.getToken() {
                                SocketService.shared.connect(token: token)
                            }
                        }
                    } else {
                        await MainActor.run {
                            state = .error("Пользователь не найден. Требуется регистрация.")
                        }
                    }
                } else {
                    let message = result["message"] as? String ?? "Ошибка верификации"
                    let lowerMessage = message.lowercased()
                    
                    if lowerMessage.contains("не найден") || lowerMessage.contains("not found") || lowerMessage.contains("требуется регистрация") {
                        await MainActor.run {
                            state = .error("REGISTRATION_REQUIRED: \(message)")
                        }
                    } else {
                        await MainActor.run {
                            state = .error(message)
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    func loginEmail() {
        guard !email.isEmpty, !password.isEmpty else {
            state = .error("Заполните все поля")
            return
        }
        
        state = .loading
        
        Task {
            do {
                let result = try await apiService.loginEmail(email: email, password: password)
                
                if result["success"] as? Bool == true {
                    if let userData = result["user"] as? [String: Any],
                       let jsonData = try? JSONSerialization.data(withJSONObject: userData),
                       let user = try? JSONDecoder().decode(UserModel.self, from: jsonData) {
                        await MainActor.run {
                            state = .authenticated(user)
                        }
                    } else {
                        await MainActor.run {
                            state = .error("Ошибка получения данных пользователя")
                        }
                    }
                } else {
                    await MainActor.run {
                        let message = result["message"] as? String ?? "Ошибка входа"
                        password = "" // Очищаем пароль при ошибке
                        state = .error(message)
                    }
                }
            } catch {
                await MainActor.run {
                    password = "" // Очищаем пароль при ошибке
                    state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    func registerEmail() {
        guard !email.isEmpty, !password.isEmpty, !displayName.isEmpty else {
            state = .error("Заполните все поля")
            return
        }
        
        state = .loading
        
        Task {
            do {
                let result = try await apiService.registerEmail(email: email, password: password, displayName: displayName)
                
                if result["success"] as? Bool == true {
                    // Сохраняем токен если он есть в ответе
                    if let token = result["token"] as? String {
                        apiService.setToken(token)
                        print("AuthViewModel: Token saved: \(token.prefix(20))...")
                    }
                    
                    if let userData = result["user"] as? [String: Any],
                       let jsonData = try? JSONSerialization.data(withJSONObject: userData),
                       let user = try? JSONDecoder().decode(UserModel.self, from: jsonData) {
                        await MainActor.run {
                            state = .authenticated(user)
                            // Подключаемся к Socket.IO после успешной регистрации
                            if let token = apiService.getToken() {
                                SocketService.shared.connect(token: token)
                            }
                        }
                    } else {
                        await MainActor.run {
                            state = .error("Ошибка получения данных пользователя")
                        }
                    }
                } else {
                    await MainActor.run {
                        let message = result["message"] as? String ?? "Ошибка регистрации"
                        password = "" // Очищаем пароль при ошибке
                        state = .error(message)
                    }
                }
            } catch {
                await MainActor.run {
                    password = "" // Очищаем пароль при ошибке
                    state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    func signOut() {
        apiService.setToken(nil)
        SocketService.shared.disconnect()
        state = .initial
        phoneNumber = ""
        otpCode = ""
        email = ""
        password = ""
        displayName = ""
    }
}
