import Foundation

class ApiService {
    static let shared = ApiService()
    
    private let baseUrl = "http://83.166.246.225:3000"
    private var token: String?
    private let tokenKey = "auth_token"
    
    private init() {
        // Восстанавливаем токен из UserDefaults при инициализации
        if let savedToken = UserDefaults.standard.string(forKey: tokenKey) {
            self.token = savedToken
            print("ApiService: Restored token from UserDefaults: \(savedToken.prefix(20))...")
        }
    }
    
    func setToken(_ token: String?) {
        self.token = token
        if let token = token {
            UserDefaults.standard.set(token, forKey: tokenKey)
            print("ApiService: Token saved to UserDefaults: \(token.prefix(20))...")
        } else {
            UserDefaults.standard.removeObject(forKey: tokenKey)
            print("ApiService: Token removed from UserDefaults")
        }
    }
    
    func getToken() -> String? {
        return token
    }
    
    // Декодирует JWT токен и возвращает user ID
    func getUserIdFromToken() -> String? {
        guard let token = token else { return nil }
        
        // JWT состоит из трех частей, разделенных точками: header.payload.signature
        let parts = token.components(separatedBy: ".")
        guard parts.count == 3 else { return nil }
        
        // Декодируем payload (вторая часть)
        let payload = parts[1]
        
        // Добавляем padding если нужно (base64url может не иметь padding)
        var base64 = payload
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 = base64.padding(toLength: base64.count + 4 - remainder, withPad: "=", startingAt: 0)
        }
        
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let userId = json["id"] as? String else {
            return nil
        }
        
        return userId
    }
    
    // MARK: - Auth
    
    func sendOtp(phoneNumber: String) async throws -> [String: Any] {
        let url = URL(string: "\(baseUrl)/api/auth/send-otp")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = ["phoneNumber": phoneNumber]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError.invalidResponse
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        if httpResponse.statusCode == 200, json["success"] as? Bool == true {
            return json
        } else {
            let message = json["message"] as? String ?? "Ошибка сервера: \(httpResponse.statusCode)"
            throw ApiError.serverError(message)
        }
    }
    
    func verifyOtp(phoneNumber: String, code: String, displayName: String? = nil) async throws -> [String: Any] {
        let url = URL(string: "\(baseUrl)/api/auth/verify-otp")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "phoneNumber": phoneNumber,
            "code": code
        ]
        
        if let displayName = displayName, !displayName.isEmpty {
            body["displayName"] = displayName
            body["name"] = displayName
            body["username"] = displayName
        }
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError.invalidResponse
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        if httpResponse.statusCode == 200 {
            if let token = json["token"] as? String {
                setToken(token)
            }
            return json
        } else {
            let message = json["message"] as? String ?? "Ошибка сервера: \(httpResponse.statusCode)"
            throw ApiError.serverError(message)
        }
    }
    
    func registerPhone(phoneNumber: String, code: String, displayName: String) async throws -> [String: Any] {
        let endpoints = [
            "\(baseUrl)/api/auth/register-phone",
            "\(baseUrl)/api/auth/phone-register",
            "\(baseUrl)/api/auth/register"
        ]
        
        let body: [String: Any] = [
            "phoneNumber": phoneNumber,
            "code": code,
            "displayName": displayName,
            "name": displayName
        ]
        
        for endpoint in endpoints {
            do {
                let url = URL(string: endpoint)!
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
                
                let (data, response) = try await URLSession.shared.data(for: request)
                
                if let httpResponse = response as? HTTPURLResponse,
                   httpResponse.statusCode == 200 {
                    let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                    if json["success"] as? Bool == true {
                        if let token = json["token"] as? String {
                            setToken(token)
                        }
                        return json
                    }
                }
            } catch {
                continue
            }
        }
        
        // Если отдельные endpoints не сработали, пробуем verify-otp с displayName
        return try await verifyOtp(phoneNumber: phoneNumber, code: code, displayName: displayName)
    }
    
    func loginEmail(email: String, password: String) async throws -> [String: Any] {
        let url = URL(string: "\(baseUrl)/api/auth/email-login")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = ["email": email, "password": password]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError.invalidResponse
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        if httpResponse.statusCode == 200, json["success"] as? Bool == true {
            if let token = json["token"] as? String {
                setToken(token)
            }
            return json
        } else {
            let message = json["message"] as? String ?? "Ошибка сервера: \(httpResponse.statusCode)"
            throw ApiError.serverError(message)
        }
    }
    
    func registerEmail(email: String, password: String, displayName: String) async throws -> [String: Any] {
        let url = URL(string: "\(baseUrl)/api/auth/email-register")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "email": email,
            "password": password,
            "displayName": displayName
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError.invalidResponse
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        if httpResponse.statusCode == 200, json["success"] as? Bool == true {
            if let token = json["token"] as? String {
                setToken(token)
            }
            return json
        } else {
            let message = json["message"] as? String ?? "Ошибка сервера: \(httpResponse.statusCode)"
            throw ApiError.serverError(message)
        }
    }
    
    // MARK: - Users
    
    func searchUsers(query: String) async throws -> [UserModel] {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/users/search?query=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let users = try JSONDecoder().decode([UserModel].self, from: data)
        return users
    }
    
    func getUserById(_ userId: String) async throws -> UserModel {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/users/\(userId)")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let user = try JSONDecoder().decode(UserModel.self, from: data)
        return user
    }
    
    func getUsersByIds(_ userIds: [String]) async throws -> [UserModel] {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/users/batch")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let body: [String: Any] = ["userIds": userIds]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let users = try JSONDecoder().decode([UserModel].self, from: data)
        return users
    }
    
    func updateProfile(id: String, displayName: String? = nil, status: String? = nil, photoUrl: String? = nil, email: String? = nil, phoneNumber: String? = nil) async throws -> [String: Any] {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/users/update")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        var body: [String: Any] = ["id": id]
        if let displayName = displayName { body["displayName"] = displayName }
        if let status = status { body["status"] = status }
        if let photoUrl = photoUrl { body["photoUrl"] = photoUrl }
        if let email = email { body["email"] = email }
        if let phoneNumber = phoneNumber { body["phoneNumber"] = phoneNumber }
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }
    
    // MARK: - Chats
    
    func createChat(participants: [String]) async throws -> ChatModel {
        guard let token = token else {
            print("ApiService: createChat - No token available")
            throw ApiError.unauthorized
        }
        
        print("ApiService: createChat - participants: \(participants)")
        
        let url = URL(string: "\(baseUrl)/api/chats/create")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let body: [String: Any] = ["participants": participants]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        print("ApiService: createChat - Sending request to \(url)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("ApiService: createChat - Response status: \(httpResponse.statusCode)")
            if httpResponse.statusCode != 200 {
                if let errorData = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let message = errorData["message"] as? String {
                    print("ApiService: createChat - Error message: \(message)")
                    throw ApiError.serverError(message)
                }
                throw ApiError.serverError("Ошибка сервера: \(httpResponse.statusCode)")
            }
        }
        
        let responseString = String(data: data, encoding: .utf8) ?? "nil"
        print("ApiService: createChat - Response data: \(responseString)")
        
        // Пробуем декодировать как ChatModel напрямую
        do {
            let chat = try JSONDecoder().decode(ChatModel.self, from: data)
            print("ApiService: createChat - Chat decoded successfully: \(chat.id)")
            return chat
        } catch {
            // Если не получилось, пробуем как объект с полем chat
            print("ApiService: createChat - Direct decode failed, trying wrapped format")
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                print("ApiService: createChat - JSON object: \(json)")
                
                // Пробуем найти chat в ответе
                if let chatData = json["chat"] as? [String: Any],
                   let chatJsonData = try? JSONSerialization.data(withJSONObject: chatData) {
                    let chat = try JSONDecoder().decode(ChatModel.self, from: chatJsonData)
                    print("ApiService: createChat - Chat decoded from 'chat' field: \(chat.id)")
                    return chat
                }
                
                // Пробуем декодировать сам объект как ChatModel
                if let chatJsonData = try? JSONSerialization.data(withJSONObject: json) {
                    let chat = try JSONDecoder().decode(ChatModel.self, from: chatJsonData)
                    print("ApiService: createChat - Chat decoded from root object: \(chat.id)")
                    return chat
                }
            }
            
            print("ApiService: createChat - Failed to decode chat: \(error)")
            throw error
        }
    }
    
    func createGroupChat(participants: [String], groupName: String, adminId: String) async throws -> ChatModel {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/chats/group")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let body: [String: Any] = [
            "participants": participants,
            "groupName": groupName,
            "adminId": adminId
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let chat = try JSONDecoder().decode(ChatModel.self, from: data)
        return chat
    }
    
    func fetchChats() async throws -> [ChatModel] {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/chats")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let chats = try JSONDecoder().decode([ChatModel].self, from: data)
        return chats
    }
    
    func fetchMessages(chatId: String) async throws -> [MessageModel] {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/chats/\(chatId)/messages")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        print("ApiService: fetchMessages - Requesting messages for chat \(chatId)")
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("ApiService: fetchMessages - Response status: \(httpResponse.statusCode)")
        }
        
        let responseString = String(data: data, encoding: .utf8) ?? "nil"
        print("ApiService: fetchMessages - Response data: \(responseString.prefix(500))")
        
        let messages = try JSONDecoder().decode([MessageModel].self, from: data)
        print("ApiService: fetchMessages - Decoded \(messages.count) messages")
        return messages
    }
    
    // MARK: - Upload
    
    func uploadFile(_ fileData: Data, fileName: String) async throws -> String {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/upload")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        print("ApiService: Uploading file \(fileName), size: \(fileData.count) bytes")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("ApiService: Upload response status: \(httpResponse.statusCode)")
            if httpResponse.statusCode != 200 {
                if let responseString = String(data: data, encoding: .utf8) {
                    print("ApiService: Upload error response: \(responseString)")
                }
            }
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        print("ApiService: Upload response JSON: \(json ?? [:])")
        
        guard let urlString = json?["url"] as? String else {
            print("ApiService: Invalid upload response - no URL field")
            throw ApiError.invalidResponse
        }
        
        print("ApiService: File uploaded successfully, URL: \(urlString)")
        
        // Проверяем, что файл действительно доступен на сервере
        let fileUrl = urlString.hasPrefix("http") ? urlString : "\(baseUrl)\(urlString)"
        if let checkUrl = URL(string: fileUrl) {
            // Ждем немного и проверяем доступность файла
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 секунды
            
            var attempts = 0
            while attempts < 3 {
                do {
                    var checkRequest = URLRequest(url: checkUrl)
                    checkRequest.httpMethod = "HEAD"
                    checkRequest.timeoutInterval = 5.0
                    let (_, checkResponse) = try await URLSession.shared.data(for: checkRequest)
                    if let httpResponse = checkResponse as? HTTPURLResponse {
                        if httpResponse.statusCode == 200 {
                            print("ApiService: File confirmed available on server")
                            break
                        } else {
                            print("ApiService: File not yet available, status: \(httpResponse.statusCode), attempt \(attempts + 1)")
                        }
                    }
                } catch {
                    print("ApiService: Error checking file availability: \(error)")
                }
                attempts += 1
                if attempts < 3 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 секунда между попытками
                }
            }
        }
        
        return urlString
    }
    
    // MARK: - Messages
    
    func sendMessage(chatId: String, text: String?, type: MessageType, mediaUrl: String? = nil, replyToMessageId: String? = nil) async throws -> MessageModel {
        guard let token = token else {
            throw ApiError.unauthorized
        }
        
        let url = URL(string: "\(baseUrl)/api/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "chatId": chatId,
            "type": type.rawValue
        ]
        
        if let text = text {
            body["text"] = text
        }
        
        if let mediaUrl = mediaUrl {
            body["mediaUrl"] = mediaUrl
        }
        
        if let replyToMessageId = replyToMessageId {
            body["replyToMessageId"] = replyToMessageId
        }
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        print("ApiService: Sending message to server: \(body)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError.invalidResponse
        }
        
        print("ApiService: Send message response status: \(httpResponse.statusCode)")
        
        if httpResponse.statusCode == 200 || httpResponse.statusCode == 201 {
            // Парсим ответ в MessageModel используя JSONDecoder
            do {
                let decoder = JSONDecoder()
                // Пробуем распарсить как объект с полем "message"
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let messageData = json["message"] as? [String: Any],
                   let messageJsonData = try? JSONSerialization.data(withJSONObject: messageData) {
                    let message = try decoder.decode(MessageModel.self, from: messageJsonData)
                    print("ApiService: Message parsed successfully: \(message.id)")
                    return message
                } else {
                    // Пробуем распарсить напрямую
                    let message = try decoder.decode(MessageModel.self, from: data)
                    print("ApiService: Message parsed successfully: \(message.id)")
                    return message
                }
            } catch {
                print("ApiService: Failed to parse message response: \(error)")
                // Если не удалось распарсить, создаем временное сообщение
                return MessageModel(
                    id: UUID().uuidString,
                    senderId: "",
                    chatId: chatId,
                    text: text,
                    type: type,
                    mediaUrl: mediaUrl,
                    timestamp: Date(),
                    replyToMessageId: replyToMessageId
                )
            }
        } else {
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let message = json["message"] as? String ?? "Ошибка сервера: \(httpResponse.statusCode)"
            throw ApiError.serverError(message)
        }
    }
}

enum ApiError: LocalizedError {
    case invalidResponse
    case unauthorized
    case serverError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Неверный ответ сервера"
        case .unauthorized:
            return "Необходима авторизация"
        case .serverError(let message):
            return message
        }
    }
}
