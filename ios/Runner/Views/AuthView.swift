import SwiftUI

struct AuthView: View {
    @StateObject private var viewModel = AuthViewModel()
    @State private var showRegistrationDialog = false
    @State private var registrationName = ""
    
    var body: some View {
        NavigationView {
            ZStack {
                if case .loading = viewModel.state {
                    ProgressView()
                } else if case .otpSent(let phone) = viewModel.state {
                    otpInputView(phone: phone)
                } else if case .authenticated(let user) = viewModel.state {
                    HomeView(currentUser: user)
                } else {
                    mainAuthView
                }
            }
            .navigationTitle(viewModel.isEmailAuth ? (viewModel.isRegister ? "Регистрация" : "Вход по почте") : "Вход по номеру")
            .alert("Ошибка", isPresented: Binding(
                get: { errorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        // Сбрасываем ошибку при закрытии alert
                        if case .error = viewModel.state {
                            viewModel.state = .initial
                        }
                    }
                    if let message = errorMessage, message.contains("REGISTRATION_REQUIRED") {
                        showRegistrationDialog = true
                    }
                }
            )) {
                Button("OK") {
                    if let message = errorMessage, message.contains("REGISTRATION_REQUIRED") {
                        showRegistrationDialog = true
                    }
                    // Сбрасываем ошибку при нажатии OK
                    if case .error = viewModel.state {
                        viewModel.state = .initial
                    }
                }
            } message: {
                if let message = errorMessage {
                    Text(message.replacingOccurrences(of: "REGISTRATION_REQUIRED: ", with: ""))
                }
            }
            .sheet(isPresented: $showRegistrationDialog) {
                registrationDialog
            }
        }
    }
    
    private var errorMessage: String? {
        if case .error(let message) = viewModel.state {
            return message
        }
        return nil
    }
    
    private var mainAuthView: some View {
        ScrollView {
            VStack(spacing: 24) {
                if !viewModel.isEmailAuth {
                    phoneAuthView
                } else {
                    emailAuthView
                }
            }
            .padding()
        }
    }
    
    private var phoneAuthView: some View {
        VStack(spacing: 24) {
            Image(systemName: "phone.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("Вход по номеру телефона")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Введите номер телефона для получения кода")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            TextField("Номер телефона", text: Binding(
                get: { viewModel.phoneNumber },
                set: { newValue in
                    viewModel.phoneNumber = newValue
                    // Сбрасываем ошибку при изменении текста
                    if case .error = viewModel.state {
                        viewModel.state = .initial
                    }
                }
            ))
                .textFieldStyle(.roundedBorder)
                .keyboardType(.phonePad)
            
            Button("Получить код") {
                viewModel.sendOtp()
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity)
            
            HStack {
                Button("Войти по почте") {
                    viewModel.isEmailAuth = true
                    viewModel.isRegister = false
                }
                Text("•")
                Button("Регистрация") {
                    viewModel.isEmailAuth = true
                    viewModel.isRegister = true
                }
            }
            .font(.subheadline)
        }
    }
    
    private func otpInputView(phone: String) -> some View {
        VStack(spacing: 16) {
            Text("Номер: \(phone)")
                .font(.subheadline)
            
            TextField("Код из SMS", text: Binding(
                get: { viewModel.otpCode },
                set: { newValue in
                    viewModel.otpCode = newValue
                    // Сбрасываем ошибку при изменении текста
                    if case .error = viewModel.state {
                        viewModel.state = .initial
                    }
                }
            ))
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)
            
            Button("Войти") {
                viewModel.verifyOtp()
            }
            .buttonStyle(.borderedProminent)
            
            Button("Изменить номер") {
                viewModel.state = .initial
                viewModel.otpCode = ""
            }
        }
        .padding()
    }
    
    private var emailAuthView: some View {
        VStack(spacing: 16) {
            if viewModel.isRegister {
                TextField("Имя", text: Binding(
                    get: { viewModel.displayName },
                    set: { newValue in
                        viewModel.displayName = newValue
                        // Сбрасываем ошибку при изменении текста
                        if case .error = viewModel.state {
                            viewModel.state = .initial
                        }
                    }
                ))
                    .textFieldStyle(.roundedBorder)
            }
            
            TextField("Email", text: Binding(
                get: { viewModel.email },
                set: { newValue in
                    viewModel.email = newValue
                    // Сбрасываем ошибку при изменении текста
                    if case .error = viewModel.state {
                        viewModel.state = .initial
                    }
                }
            ))
                .textFieldStyle(.roundedBorder)
                .keyboardType(.emailAddress)
                .autocapitalization(.none)
            
            SecureField("Пароль", text: Binding(
                get: { viewModel.password },
                set: { newValue in
                    viewModel.password = newValue
                    // Сбрасываем ошибку при изменении текста
                    if case .error = viewModel.state {
                        viewModel.state = .initial
                    }
                }
            ))
                .textFieldStyle(.roundedBorder)
            
            Button(viewModel.isRegister ? "Зарегистрироваться" : "Войти") {
                if viewModel.isRegister {
                    viewModel.registerEmail()
                } else {
                    viewModel.loginEmail()
                }
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity)
            
            HStack {
                Button(viewModel.isRegister ? "Уже есть аккаунт? Войти" : "Нет аккаунта? Регистрация") {
                    viewModel.isRegister.toggle()
                    if !viewModel.isRegister {
                        viewModel.displayName = ""
                    }
                }
                Text("•")
                Button("Войти по номеру") {
                    viewModel.isEmailAuth = false
                    viewModel.isRegister = false
                }
            }
            .font(.subheadline)
        }
        .padding()
    }
    
    private var registrationDialog: some View {
        NavigationView {
            VStack(spacing: 16) {
                Text("Этот номер телефона не зарегистрирован. Введите ваше имя для регистрации:")
                    .multilineTextAlignment(.center)
                
                TextField("Имя", text: $registrationName)
                    .textFieldStyle(.roundedBorder)
                
                HStack {
                    Button("Отмена") {
                        showRegistrationDialog = false
                        registrationName = ""
                    }
                    
                    Button("Зарегистрироваться") {
                        viewModel.verifyOtp(displayName: registrationName)
                        showRegistrationDialog = false
                        registrationName = ""
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .navigationTitle("Регистрация")
        }
    }
}
