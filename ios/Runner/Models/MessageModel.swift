import Foundation

enum MessageType: String, Codable {
    case text
    case audio
    case image
    case file
    case video
}

struct MessageModel: Codable, Identifiable, Equatable {
    let id: String
    let senderId: String
    let chatId: String
    let text: String?
    let type: MessageType
    let mediaUrl: String?
    let timestamp: Date
    let replyToMessageId: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case senderId
        case chatId
        case text
        case type
        case mediaUrl
        case timestamp
        case replyToMessageId
    }
    
    init(id: String, senderId: String, chatId: String, text: String? = nil, type: MessageType = .text, mediaUrl: String? = nil, timestamp: Date = Date(), replyToMessageId: String? = nil) {
        self.id = id
        self.senderId = senderId
        self.chatId = chatId
        self.text = text
        self.type = type
        self.mediaUrl = mediaUrl
        self.timestamp = timestamp
        self.replyToMessageId = replyToMessageId
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        senderId = try container.decode(String.self, forKey: .senderId)
        chatId = try container.decode(String.self, forKey: .chatId)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        
        let typeString = try container.decode(String.self, forKey: .type)
        type = MessageType(rawValue: typeString) ?? .text
        
        mediaUrl = try container.decodeIfPresent(String.self, forKey: .mediaUrl)
        replyToMessageId = try container.decodeIfPresent(String.self, forKey: .replyToMessageId)
        
        // Обработка timestamp - может быть Int или String
        if let timestampInt = try? container.decode(Int64.self, forKey: .timestamp) {
            timestamp = Date(timeIntervalSince1970: TimeInterval(timestampInt) / 1000.0)
        } else if let timestampString = try? container.decode(String.self, forKey: .timestamp),
                  let date = ISO8601DateFormatter().date(from: timestampString) {
            timestamp = date
        } else {
            timestamp = Date()
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(senderId, forKey: .senderId)
        try container.encode(chatId, forKey: .chatId)
        try container.encodeIfPresent(text, forKey: .text)
        try container.encode(type.rawValue, forKey: .type)
        try container.encodeIfPresent(mediaUrl, forKey: .mediaUrl)
        try container.encode(Int64(timestamp.timeIntervalSince1970 * 1000), forKey: .timestamp)
        try container.encodeIfPresent(replyToMessageId, forKey: .replyToMessageId)
    }
}
