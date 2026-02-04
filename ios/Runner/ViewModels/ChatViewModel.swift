import Foundation
import Combine

class ChatViewModel: ObservableObject {
    @Published var chats: [ChatModel] = []
    @Published var messages: [MessageModel] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let apiService = ApiService.shared
    private let socketService = SocketService.shared
    private var cancellables = Set<AnyCancellable>()
    private let currentUserId: String
    private var currentChatId: String?
    
    init(currentUserId: String) {
        self.currentUserId = currentUserId
        SocketService.shared.setCurrentUserId(currentUserId)
        setupSocketListeners()
    }
    
    private func setupSocketListeners() {
        socketService.onNewMessage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                guard let self = self else { return }
                print("ChatViewModel: Received new message via Socket: \(message.id) for chat \(message.chatId), current chat: \(self.currentChatId ?? "none")")
                
                // Проверяем, что сообщение относится к текущему открытому чату
                if let currentChatId = self.currentChatId, message.chatId == currentChatId {
                    // Добавляем сообщение, если его еще нет
                    if !self.messages.contains(where: { $0.id == message.id }) {
                        print("ChatViewModel: Adding message \(message.id) to current chat")
                        self.messages.append(message)
                        self.messages.sort { $0.timestamp < $1.timestamp }
                        print("ChatViewModel: Total messages now: \(self.messages.count)")
                    } else {
                        print("ChatViewModel: Message \(message.id) already exists, skipping")
                    }
                } else {
                    print("ChatViewModel: Message for different chat (\(message.chatId)), ignoring")
                }
                // Всегда обновляем список чатов при получении сообщения (как на Android)
                self.loadChats()
            }
            .store(in: &cancellables)
        
        // Подписываемся на уведомления о подключении Socket.IO
        NotificationCenter.default.publisher(for: NSNotification.Name("SocketConnected"))
            .sink { [weak self] _ in
                print("ChatViewModel: Socket connected, loading chats and joining all")
                self?.loadChatsAndJoin()
            }
            .store(in: &cancellables)
        
        // Подписываемся на уведомления о создании чата
        NotificationCenter.default.publisher(for: NSNotification.Name("ChatCreated"))
            .sink { [weak self] _ in
                print("ChatViewModel: Chat created event received, reloading chats")
                self?.loadChatsAndJoin()
            }
            .store(in: &cancellables)
    }
    
    private func loadChatsAndJoin() {
        Task {
            do {
                let fetchedChats = try await apiService.fetchChats()
                await MainActor.run {
                    self.chats = fetchedChats
                    // Подписываемся на все чаты (как на Android)
                    let chatIds = fetchedChats.map { $0.id }
                    SocketService.shared.joinAllChats(chatIds)
                    print("ChatViewModel: Joined \(chatIds.count) chats")
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func loadChats() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let fetchedChats = try await apiService.fetchChats()
                await MainActor.run {
                    self.chats = fetchedChats
                    self.isLoading = false
                    // Подписываемся на все чаты при загрузке
                    let chatIds = fetchedChats.map { $0.id }
                    SocketService.shared.joinAllChats(chatIds)
                    print("ChatViewModel: Loaded \(fetchedChats.count) chats, joined all")
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }
    
    func loadMessages(chatId: String) {
        currentChatId = chatId
        isLoading = true
        errorMessage = nil
        
        socketService.joinChat(chatId)
        
        Task { @MainActor in
            do {
                let fetchedMessages = try await apiService.fetchMessages(chatId: chatId)
                // Фильтруем только сообщения для текущего чата
                self.messages = fetchedMessages
                    .filter { $0.chatId == chatId }
                    .sorted { $0.timestamp < $1.timestamp }
                self.isLoading = false
                print("ChatViewModel: Loaded \(self.messages.count) messages for chat \(chatId)")
            } catch {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
                print("ChatViewModel: Error loading messages: \(error)")
            }
        }
    }
    
    func sendMessage(chatId: String, text: String?, type: MessageType = .text, fileData: Data? = nil, fileName: String? = nil, replyToMessageId: String? = nil) {
        Task { @MainActor in
            var mediaUrl: String? = nil
            
            if let fileData = fileData, let fileName = fileName {
                do {
                    print("ChatViewModel: Uploading file \(fileName), size: \(fileData.count) bytes")
                    mediaUrl = try await apiService.uploadFile(fileData, fileName: fileName)
                    print("ChatViewModel: File uploaded, mediaUrl: \(mediaUrl ?? "nil")")
                } catch {
                    errorMessage = "Ошибка загрузки файла: \(error.localizedDescription)"
                    print("ChatViewModel: File upload error: \(error)")
                    return
                }
            }
            
            let encryptedText = text != nil ? EncryptionService.encrypt(text!) : nil
            
            // Отправляем только через Socket.IO, как на Android
            print("ChatViewModel: Sending message via Socket.IO")
            socketService.sendMessage(chatId: chatId, text: encryptedText, type: type, mediaUrl: mediaUrl, replyToMessageId: replyToMessageId)
        }
    }
    
    func deleteMessage(chatId: String, messageId: String) {
        socketService.deleteMessage(chatId: chatId, messageId: messageId)
    }
    
    func createChat(otherUserId: String) async throws -> ChatModel {
        return try await apiService.createChat(participants: [currentUserId, otherUserId])
    }
    
    func createGroupChat(participants: [String], groupName: String) async throws -> ChatModel {
        return try await apiService.createGroupChat(participants: participants, groupName: groupName, adminId: currentUserId)
    }
    
    func searchUsers(query: String) async throws -> [UserModel] {
        return try await apiService.searchUsers(query: query)
    }
    
    func getUsersByIds(_ userIds: [String]) async throws -> [UserModel] {
        return try await apiService.getUsersByIds(userIds)
    }
    
    func getUserById(_ userId: String) async throws -> UserModel {
        return try await apiService.getUserById(userId)
    }
    
    func updateGroupName(chatId: String, name: String) async throws {
        socketService.updateGroupName(chatId: chatId, groupName: name)
        // Обновляем локально
        if let index = chats.firstIndex(where: { $0.id == chatId }) {
            chats[index].groupName = name
        }
    }
    
    func addGroupMember(chatId: String, userId: String) async throws {
        socketService.addGroupMember(chatId: chatId, userId: userId)
    }
    
    func removeGroupMember(chatId: String, userId: String) async throws {
        socketService.removeGroupMember(chatId: chatId, userId: userId)
    }
    
    func deleteGroup(chatId: String) async throws {
        socketService.deleteGroup(chatId: chatId)
    }
}
