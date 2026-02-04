import SwiftUI

struct HomeView: View {
    let currentUser: UserModel
    @StateObject private var chatViewModel: ChatViewModel
    @StateObject private var themeManager = ThemeManager.shared
    @State private var selectedChat: ChatModel?
    @State private var showProfile = false
    @State private var showNewChat = false
    @State private var newlyCreatedChatId: String?
    
    init(currentUser: UserModel) {
        self.currentUser = currentUser
        _chatViewModel = StateObject(wrappedValue: ChatViewModel(currentUserId: currentUser.id))
    }
    
    var body: some View {
        NavigationView {
            List {
                ForEach(chatViewModel.chats) { chat in
                    ChatRowView(chat: chat, currentUserId: currentUser.id)
                        .onTapGesture {
                            selectedChat = chat
                        }
                }
            }
            .navigationTitle("Чаты")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showProfile = true
                    } label: {
                        Image(systemName: "person.circle")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showNewChat = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .onAppear {
                // Убеждаемся что Socket.IO подключен
                if let token = ApiService.shared.getToken(), !SocketService.shared.isConnected {
                    print("HomeView: Socket not connected, connecting...")
                    SocketService.shared.connect(token: token)
                }
                chatViewModel.loadChats()
            }
            .fullScreenCover(item: $selectedChat) { chat in
                NavigationView {
                    ChatView(chat: chat, currentUser: currentUser, viewModel: chatViewModel)
                }
            }
            .sheet(isPresented: $showProfile) {
                ProfileView(user: currentUser)
            }
            .sheet(isPresented: $showNewChat) {
                NewChatView(
                    currentUser: currentUser,
                    chatViewModel: chatViewModel,
                    onChatCreated: { chatId in
                        print("HomeView: Chat created with ID: \(chatId)")
                        newlyCreatedChatId = chatId
                        showNewChat = false
                        // Обновляем список чатов
                        chatViewModel.loadChats()
                    }
                )
            }
            .onChange(of: chatViewModel.chats) { chats in
                // Если был создан новый чат, открываем его
                if let newChatId = newlyCreatedChatId,
                   let chat = chats.first(where: { $0.id == newChatId }) {
                    selectedChat = chat
                    newlyCreatedChatId = nil
                }
            }
        }
        .preferredColorScheme(themeManager.isDarkMode ? .dark : .light)
    }
}

struct ChatRowView: View {
    let chat: ChatModel
    let currentUserId: String
    
    var body: some View {
        HStack {
            Circle()
                .fill(Color.blue)
                .frame(width: 50, height: 50)
                .overlay {
                    Text(chatTitle.prefix(1).uppercased())
                        .foregroundColor(.white)
                        .font(.headline)
                }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(chatTitle)
                    .font(.headline)
                
                if let lastMessage = chat.lastMessage {
                    Text(lastMessage)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            if let timestamp = chat.lastMessageTimestamp {
                Text(formatDate(timestamp))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
    
    private var chatTitle: String {
        if chat.isGroup {
            return chat.groupName ?? "Группа"
        } else {
            // В реальном приложении здесь нужно получить имя другого участника
            return "Чат"
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
        } else {
            formatter.dateFormat = "dd.MM"
        }
        return formatter.string(from: date)
    }
}
