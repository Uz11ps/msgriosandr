import Foundation
import Combine
import SocketIO

class SocketService: ObservableObject {
    static let shared = SocketService()
    
    private let baseUrl = "http://83.166.246.225:3000"
    private var manager: SocketManager?
    private var socket: SocketIOClient?
    private var token: String?
    private var currentUserId: String?
    private var authErrorCount = 0 // Счетчик ошибок аутентификации
    
    @Published var isConnected = false
    @Published var newMessage: MessageModel?
    @Published var incomingCall: [String: Any]?
    @Published var chatsUpdated = false
    
    private var messageSubject = PassthroughSubject<MessageModel, Never>()
    private var callSubject = PassthroughSubject<[String: Any], Never>()
    private var callAcceptedSubject = PassthroughSubject<[String: Any], Never>() // Событие принятия звонка
    private var chatsSubject = PassthroughSubject<[ChatModel], Never>()
    
    var onNewMessage: AnyPublisher<MessageModel, Never> {
        messageSubject.eraseToAnyPublisher()
    }
    
    var onIncomingCall: AnyPublisher<[String: Any], Never> {
        callSubject.eraseToAnyPublisher()
    }
    
    var onCallAccepted: AnyPublisher<[String: Any], Never> {
        callAcceptedSubject.eraseToAnyPublisher()
    }
    
    var onChatsUpdated: AnyPublisher<[ChatModel], Never> {
        chatsSubject.eraseToAnyPublisher()
    }
    
    private init() {}
    
    func connect(token: String) {
        self.token = token
        authErrorCount = 0 // Сбрасываем счетчик ошибок при новом подключении
        
        print("SocketService: 🔌 Starting connection to \(baseUrl) with token: \(token.prefix(20))...")
        
        // Отключаем предыдущее соединение если есть
        if socket != nil || manager != nil {
            print("SocketService: Disconnecting existing connection...")
            disconnect()
            // Даем время на отключение
            Thread.sleep(forTimeInterval: 0.3)
        }
        
        // Создаем конфигурацию с токеном в auth (как на Android)
        // На Android используется setAuth({'token': token}) и enableForceNew()
        // Пробуем передать токен и через connectParams (в объекте auth), и через extraHeaders (в заголовке Authorization)
        // REST API использует Authorization: Bearer token, поэтому пробуем оба способа
        let config: SocketIOClientConfiguration = [
            .log(true), // Включаем логи для отладки
            .compress,
            .forceWebsockets(true),
            .forceNew(true), // Принудительно новое соединение (как enableForceNew на Android)
            .connectParams(["token": token]), // Передает токен в объекте auth при handshake (как setAuth на Android)
            .extraHeaders(["Authorization": "Bearer \(token)"]) // Также пробуем через заголовок (как в REST API)
        ]
        
        guard let url = URL(string: baseUrl) else {
            print("SocketService: ❌ ERROR - Invalid URL: \(baseUrl)")
            return
        }
        
        print("SocketService: Creating SocketManager with URL: \(url)")
        manager = SocketManager(socketURL: url, config: config)
        socket = manager?.defaultSocket
        
        guard let socket = socket else {
            print("SocketService: ❌ ERROR - Failed to create socket")
            return
        }
        
        print("SocketService: Socket created, setting up event handlers...")
        setupEventHandlers()
        
        print("SocketService: 🔌 Calling socket.connect()...")
        socket.connect()
        print("SocketService: Socket connect() called, initial status: \(socket.status)")
        
        // Проверяем статус через секунду
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            if let socket = self?.socket {
                print("SocketService: Socket status after 1 second: \(socket.status)")
                if socket.status != .connected {
                    print("SocketService: ⚠️ Socket still not connected, status: \(socket.status)")
                }
            }
        }
    }
    
    private func setupEventHandlers() {
        guard let socket = socket else { return }
        
        socket.on(clientEvent: .connect) { [weak self] data, ack in
            print("SocketService: ✅ Connected successfully to \(self?.baseUrl ?? "unknown")")
            print("SocketService: Connection data: \(data)")
            
            // Если токен есть, пробуем аутентифицироваться через emit (на случай если сервер требует это)
            if let token = self?.token {
                print("SocketService: Attempting authentication via emit with token")
                socket.emit("authenticate", ["token": token])
            }
            
            DispatchQueue.main.async {
                self?.isConnected = true
                print("SocketService: isConnected set to true")
                // Уведомляем о подключении для загрузки чатов
                NotificationCenter.default.post(name: NSNotification.Name("SocketConnected"), object: nil)
            }
        }
        
        socket.on(clientEvent: .disconnect) { [weak self] data, ack in
            print("SocketService: ❌ Disconnected: \(data)")
            DispatchQueue.main.async {
                self?.isConnected = false
            }
        }
        
        socket.on(clientEvent: .error) { [weak self] data, ack in
            print("SocketService: ⚠️ Error: \(data)")
            guard let self = self else { return }
            
            // Проверяем на ошибку аутентификации
            if let errorDict = data.first as? [String: Any],
               let message = errorDict["message"] as? String,
               message == "Auth error" {
                self.authErrorCount += 1
                print("SocketService: ❌ Auth error detected (count: \(self.authErrorCount))")
                
                // Останавливаем переподключения после 3 попыток
                if self.authErrorCount >= 3 {
                    print("SocketService: ❌ Too many auth errors, stopping reconnection attempts")
                    DispatchQueue.main.async {
                        self.isConnected = false
                    }
                    return
                }
                
                // Если токен есть, но ошибка аутентификации - возможно токен неверный
                print("SocketService: ⚠️ Token might be invalid or expired")
            } else if let error = data.first as? String {
                print("SocketService: Error details: \(error)")
            }
        }
        
        socket.on(clientEvent: .reconnect) { [weak self] data, ack in
            print("SocketService: 🔄 Reconnecting...")
        }
        
        socket.on(clientEvent: .reconnectAttempt) { [weak self] data, ack in
            print("SocketService: 🔄 Reconnect attempt")
        }
        
        socket.on("new_message") { [weak self] data, ack in
            print("SocketService: Received new_message event: \(data)")
            guard let self = self else { return }
            
            // На Android данные приходят напрямую как словарь, не в массиве
            var messageDict: [String: Any]?
            
            if let dict = data[0] as? [String: Any] {
                messageDict = dict
            } else if let dict = data as? [String: Any] {
                messageDict = dict
            }
            
            if let messageDict = messageDict {
                do {
                    let jsonData = try JSONSerialization.data(withJSONObject: messageDict)
                    let decoder = JSONDecoder()
                    let message = try decoder.decode(MessageModel.self, from: jsonData)
                    
                    print("SocketService: Parsed message: \(message.id) for chat \(message.chatId)")
                    DispatchQueue.main.async {
                        self.messageSubject.send(message)
                        self.newMessage = message
                    }
                } catch {
                    print("SocketService: Error parsing message: \(error)")
                    if let error = error as? DecodingError {
                        print("SocketService: Decoding error details: \(error)")
                    }
                }
            } else {
                print("SocketService: Could not extract message dict from: \(data)")
            }
        }
        
        socket.on("incoming_call") { [weak self] data, ack in
            print("SocketService: Received incoming_call event: \(data)")
            print("SocketService: Data type: \(type(of: data)), count: \(data.count)")
            guard let self = self else { return }
            
            // Данные могут приходить в разных форматах
            var callData: [String: Any]?
            
            // Пробуем разные форматы
            if data.count > 0 {
                if let dict = data[0] as? [String: Any] {
                    print("SocketService: Found dict in data[0]")
                    callData = dict
                } else {
                    print("SocketService: data[0] is not a dict, type: \(type(of: data[0]))")
                }
            }
            
            if callData == nil {
                if let dict = data as? [String: Any] {
                    print("SocketService: Found dict in data itself")
                    callData = dict
                }
            }
            
            if let callData = callData {
                print("SocketService: ✅ Parsed incoming_call data: \(callData)")
                print("SocketService: Call data keys: \(callData.keys)")
                DispatchQueue.main.async {
                    print("SocketService: Sending to callSubject...")
                    self.callSubject.send(callData)
                    print("SocketService: Setting incomingCall property...")
                    self.incomingCall = callData
                    print("SocketService: ✅ Published incoming call to subscribers, incomingCall is now: \(self.incomingCall != nil ? "set" : "nil")")
                    if let setCall = self.incomingCall {
                        print("SocketService: Verified incomingCall contains: \(setCall)")
                    }
                }
            } else {
                print("SocketService: ❌ ERROR - Could not parse incoming_call data")
                print("SocketService: Data structure: \(data)")
                for (index, item) in data.enumerated() {
                    print("SocketService:   [\(index)]: \(item), type: \(type(of: item))")
                    if let dict = item as? [String: Any] {
                        print("SocketService:     Dict keys: \(dict.keys)")
                    }
                }
            }
        }
        
        socket.on("incoming_group_call") { [weak self] data, ack in
            print("SocketService: Received incoming_group_call event: \(data)")
            guard let self = self else { return }
            
            if var callData = data[0] as? [String: Any] {
                callData["isGroup"] = true
                DispatchQueue.main.async {
                    self.callSubject.send(callData)
                    self.incomingCall = callData
                }
            }
        }
        
        socket.on("chat_created") { [weak self] data, ack in
            print("SocketService: Received chat_created event: \(data)")
            // Уведомляем о создании чата для обновления списка
            DispatchQueue.main.async {
                self?.chatsUpdated = true
                NotificationCenter.default.post(name: NSNotification.Name("ChatCreated"), object: nil)
            }
        }
        
        socket.on("call_accepted") { [weak self] data, ack in
            print("SocketService: 📞 Received call_accepted event, raw data: \(data)")
            print("SocketService: Data type: \(type(of: data)), count: \(data.count)")
            guard let self = self else { return }
            
            var callData: [String: Any]?
            
            // Socket.IO может отправлять данные в разных форматах
            if data.count > 0 {
                if let dict = data[0] as? [String: Any] {
                    callData = dict
                    print("SocketService: Parsed call_accepted from data[0]: \(dict)")
                } else if let array = data[0] as? [Any], array.count > 0, let dict = array[0] as? [String: Any] {
                    callData = dict
                    print("SocketService: Parsed call_accepted from nested array: \(dict)")
                }
            }
            
            // Если не получилось распарсить, пробуем другой формат
            if callData == nil {
                if let dict = data as? [String: Any] {
                    callData = dict
                    print("SocketService: Parsed call_accepted from data directly: \(dict)")
                }
            }
            
            if let callData = callData {
                print("SocketService: ✅ Call accepted parsed successfully: \(callData)")
                print("SocketService: Call data keys: \(callData.keys.joined(separator: ", "))")
                DispatchQueue.main.async {
                    print("SocketService: Sending call_accepted to subscribers via Combine...")
                    self.callAcceptedSubject.send(callData)
                    print("SocketService: ✅ Call accepted event sent to subscribers")
                }
            } else {
                print("SocketService: ⚠️ Failed to parse call_accepted event, data: \(data)")
            }
        }
    }
    
    func setCurrentUserId(_ userId: String) {
        self.currentUserId = userId
    }
    
    func disconnect() {
        print("SocketService: Disconnecting...")
        socket?.disconnect()
        socket = nil
        manager = nil
        DispatchQueue.main.async {
            self.isConnected = false
        }
        print("SocketService: Disconnected")
    }
    
    func joinChat(_ chatId: String) {
        // На Android отправляется просто строка, а не объект
        socket?.emit("join_chat", chatId)
        print("SocketService: Emitted join_chat with chatId: \(chatId)")
    }
    
    func joinAllChats(_ chatIds: [String]) {
        for chatId in chatIds {
            joinChat(chatId)
        }
    }
    
    func sendMessage(chatId: String, text: String?, type: MessageType, mediaUrl: String? = nil, replyToMessageId: String? = nil) {
        // Не пытаемся отправлять сообщения если есть ошибка аутентификации
        if authErrorCount >= 3 {
            print("SocketService: ❌ Cannot send message - auth error limit reached")
            return
        }
        
        // Проверяем подключение и переподключаемся если нужно
        if socket == nil || socket?.status != .connected {
            print("SocketService: ⚠️ Socket not connected (socket: \(socket != nil), status: \(socket?.status.rawValue ?? -1)), reconnecting...")
            if let token = token, authErrorCount < 3 {
                connect(token: token)
                // Ждем подключения и пробуем снова (только один раз)
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                    guard let self = self, let socket = self.socket, socket.status == .connected else {
                        print("SocketService: ❌ Still not connected after 2 seconds, message not sent")
                        return
                    }
                    self.sendMessage(chatId: chatId, text: text, type: type, mediaUrl: mediaUrl, replyToMessageId: replyToMessageId)
                }
            } else {
                print("SocketService: ❌ No token available or auth error limit reached, cannot reconnect")
            }
            return
        }
        
        guard let socket = socket else {
            print("SocketService: ❌ Socket is nil after check")
            return
        }
        
        let messageData: [String: Any] = [
            "chatId": chatId,
            "text": text ?? "",
            "type": type.rawValue,
            "mediaUrl": mediaUrl ?? "",
            "replyToMessageId": replyToMessageId ?? ""
        ]
        
        socket.emit("send_message", messageData)
        print("SocketService: ✅ Emitted send_message: \(messageData)")
    }
    
    func deleteMessage(chatId: String, messageId: String) {
        socket?.emit("delete_message", [
            "chatId": chatId,
            "messageId": messageId
        ])
    }
    
    func startCall(toUserId: String, chatId: String, type: String) {
        socket?.emit("call_user", [
            "to": toUserId,
            "channelName": chatId,
            "type": type
        ])
        print("SocketService: Emitted call_user to \(toUserId), type: \(type)")
    }
    
    func startGroupCall(participantIds: [String], chatId: String, type: String) {
        socket?.emit("group_call", [
            "participants": participantIds,
            "channelName": chatId,
            "type": type
        ])
        print("SocketService: Emitted group_call with \(participantIds.count) participants")
    }
    
    func endCall(chatId: String) {
        socket?.emit("end_call", ["channelName": chatId])
        print("SocketService: Emitted end_call for \(chatId)")
    }
    
    func acceptCall(chatId: String, from: String) {
        guard let socket = socket else {
            print("SocketService: ⚠️ ERROR - Socket is nil, cannot send call_accepted")
            return
        }
        
        guard socket.status == .connected else {
            print("SocketService: ⚠️ ERROR - Socket is not connected (status: \(socket.status)), cannot send call_accepted")
            return
        }
        
        let data: [String: Any] = ["chatId": chatId, "from": from]
        print("SocketService: 📤 Emitting call_accepted with data: \(data)")
        print("SocketService: Socket status: \(socket.status), isConnected: \(isConnected)")
        print("SocketService: Socket ID: \(socket.sid ?? "nil")")
        
        // Отправляем событие
        socket.emit("call_accepted", data)
        print("SocketService: ✅ Emitted call_accepted for chatId: \(chatId), from: \(from)")
        
        // Проверяем статус после отправки
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            print("SocketService: Socket status after emit: \(socket.status)")
        }
    }
    
    func addGroupMember(chatId: String, userId: String) {
        socket?.emit("add_group_member", [
            "chatId": chatId,
            "userId": userId
        ])
    }
    
    func removeGroupMember(chatId: String, userId: String) {
        socket?.emit("remove_group_member", [
            "chatId": chatId,
            "userId": userId
        ])
    }
    
    func updateGroupName(chatId: String, groupName: String) {
        socket?.emit("update_group_name", [
            "chatId": chatId,
            "groupName": groupName
        ])
    }
    
    func deleteGroup(chatId: String) {
        socket?.emit("delete_group", ["chatId": chatId])
    }
}
