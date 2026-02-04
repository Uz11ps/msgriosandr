import Foundation

struct ChatModel: Codable, Identifiable, Equatable {
    let id: String
    let participants: [String]
    let lastMessage: String?
    let lastMessageTimestamp: Date?
    let isGroup: Bool
    var groupName: String?
    let groupAdminId: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case participants
        case lastMessage
        case lastMessageTimestamp
        case isGroup
        case groupName
        case groupAdminId
    }
    
    init(id: String, participants: [String], lastMessage: String? = nil, lastMessageTimestamp: Date? = nil, isGroup: Bool = false, groupName: String? = nil, groupAdminId: String? = nil) {
        self.id = id
        self.participants = participants
        self.lastMessage = lastMessage
        self.lastMessageTimestamp = lastMessageTimestamp
        self.isGroup = isGroup
        self.groupName = groupName
        self.groupAdminId = groupAdminId
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        
        // Обработка participants - может быть строкой JSON или массивом
        if let participantsString = try? container.decode(String.self, forKey: .participants),
           let data = participantsString.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            participants = decoded
        } else {
            participants = try container.decode([String].self, forKey: .participants)
        }
        
        lastMessage = try container.decodeIfPresent(String.self, forKey: .lastMessage)
        
        if let timestamp = try? container.decodeIfPresent(Int64.self, forKey: .lastMessageTimestamp) {
            lastMessageTimestamp = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
        } else {
            lastMessageTimestamp = nil
        }
        
        // Обработка isGroup - может быть Bool или Int
        if let isGroupInt = try? container.decodeIfPresent(Int.self, forKey: .isGroup) {
            isGroup = isGroupInt == 1
        } else {
            isGroup = try container.decodeIfPresent(Bool.self, forKey: .isGroup) ?? false
        }
        
        groupName = try container.decodeIfPresent(String.self, forKey: .groupName)
        groupAdminId = try container.decodeIfPresent(String.self, forKey: .groupAdminId)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        
        if let jsonData = try? JSONEncoder().encode(participants),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            try container.encode(jsonString, forKey: .participants)
        } else {
            try container.encode(participants, forKey: .participants)
        }
        
        try container.encodeIfPresent(lastMessage, forKey: .lastMessage)
        if let timestamp = lastMessageTimestamp {
            try container.encode(Int64(timestamp.timeIntervalSince1970 * 1000), forKey: .lastMessageTimestamp)
        }
        try container.encode(isGroup ? 1 : 0, forKey: .isGroup)
        try container.encodeIfPresent(groupName, forKey: .groupName)
        try container.encodeIfPresent(groupAdminId, forKey: .groupAdminId)
    }
}
