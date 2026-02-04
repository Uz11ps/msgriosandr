import SwiftUI

struct ProfileView: View {
    let user: UserModel
    @Environment(\.dismiss) var dismiss
    @StateObject private var authViewModel = AuthViewModel()
    @StateObject private var themeManager = ThemeManager.shared
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                if let photoUrl = user.photoUrl, let url = URL(string: "http://83.166.246.225:3000\(photoUrl)") {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.blue)
                            .overlay {
                                Text(user.displayName?.prefix(1).uppercased() ?? "?")
                                    .font(.title)
                                    .foregroundColor(.white)
                            }
                    }
                    .frame(width: 100, height: 100)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 100, height: 100)
                        .overlay {
                            Text(user.displayName?.prefix(1).uppercased() ?? "?")
                                .font(.title)
                                .foregroundColor(.white)
                        }
                }
                
                Text(user.displayName ?? "Без имени")
                    .font(.title2)
                    .fontWeight(.bold)
                
                if let status = user.status {
                    Text(status)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    if let phone = user.phoneNumber {
                        Label(phone, systemImage: "phone")
                    }
                    if let email = user.email {
                        Label(email, systemImage: "envelope")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                
                // Переключатель темы
                HStack {
                    Image(systemName: themeManager.isDarkMode ? "moon.fill" : "sun.max.fill")
                        .foregroundColor(themeManager.isDarkMode ? .blue : .orange)
                    
                    Text(themeManager.isDarkMode ? "Темная тема" : "Светлая тема")
                        .font(.body)
                    
                    Spacer()
                    
                    Toggle("", isOn: Binding(
                        get: { themeManager.isDarkMode },
                        set: { _ in themeManager.toggleTheme() }
                    ))
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
                
                Spacer()
                
                Button("Выйти") {
                    authViewModel.signOut()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .foregroundColor(.red)
            }
            .padding()
            .navigationTitle("Профиль")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct NewChatView: View {
    let currentUser: UserModel
    @ObservedObject var chatViewModel: ChatViewModel
    var onChatCreated: ((String) -> Void)?
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""
    @State private var searchResults: [UserModel] = []
    @State private var isSearching = false
    @State private var isCreatingChat = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            VStack {
                TextField("Поиск пользователей", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .onSubmit {
                        searchUsers()
                    }
                    .disabled(isCreatingChat)
                
                if isSearching {
                    ProgressView("Поиск...")
                } else if isCreatingChat {
                    VStack(spacing: 16) {
                        ProgressView("Создание чата...")
                        Text("Пожалуйста, подождите")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    if searchResults.isEmpty && !searchText.isEmpty {
                        Text("Пользователи не найдены")
                            .foregroundColor(.secondary)
                            .padding()
                    } else {
                        List(searchResults) { user in
                            Button {
                                createChat(with: user)
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(Color.blue)
                                        .frame(width: 40, height: 40)
                                        .overlay {
                                            Text(user.displayName?.prefix(1).uppercased() ?? "?")
                                                .foregroundColor(.white)
                                        }
                                    
                                    VStack(alignment: .leading) {
                                        Text(user.displayName ?? "Без имени")
                                            .foregroundColor(.primary)
                                        if let phone = user.phoneNumber {
                                            Text(phone)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    
                                    Spacer()
                                }
                            }
                            .disabled(isCreatingChat)
                        }
                    }
                }
            }
            .navigationTitle("Новый чат")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .disabled(isCreatingChat)
                }
            }
            .alert("Ошибка", isPresented: .constant(errorMessage != nil)) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                if let message = errorMessage {
                    Text(message)
                }
            }
        }
    }
    
    private func searchUsers() {
        guard !searchText.isEmpty else { return }
        isSearching = true
        searchResults = []
        
        Task {
            do {
                let results = try await chatViewModel.searchUsers(query: searchText)
                await MainActor.run {
                    searchResults = results.filter { $0.id != currentUser.id }
                    isSearching = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Ошибка поиска: \(error.localizedDescription)"
                    isSearching = false
                }
            }
        }
    }
    
    private func createChat(with user: UserModel) {
        guard !isCreatingChat else { return }
        isCreatingChat = true
        
        print("NewChatView: Creating chat with user \(user.id) (\(user.displayName ?? "no name"))")
        
        Task {
            do {
                print("NewChatView: Calling chatViewModel.createChat...")
                let chat = try await chatViewModel.createChat(otherUserId: user.id)
                print("NewChatView: Chat created successfully: \(chat.id)")
                
                await MainActor.run {
                    // Обновляем список чатов
                    print("NewChatView: Reloading chats list...")
                    chatViewModel.loadChats()
                    isCreatingChat = false
                    
                    // Вызываем callback для открытия созданного чата
                    onChatCreated?(chat.id)
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    let errorDesc = error.localizedDescription
                    print("NewChatView: Error creating chat: \(error)")
                    print("NewChatView: Error description: \(errorDesc)")
                    errorMessage = "Ошибка создания чата: \(errorDesc)"
                    isCreatingChat = false
                }
            }
        }
    }
}
