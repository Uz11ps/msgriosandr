import Foundation

struct UserModel: Codable, Identifiable, Equatable {
    let id: String
    let phoneNumber: String?
    let email: String?
    let displayName: String?
    let photoUrl: String?
    let status: String?
    let lastSeen: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case phoneNumber
        case email
        case displayName
        case photoUrl
        case status
        case lastSeen
    }
    
    init(id: String, phoneNumber: String? = nil, email: String? = nil, displayName: String? = nil, photoUrl: String? = nil, status: String? = nil, lastSeen: Date? = nil) {
        self.id = id
        self.phoneNumber = phoneNumber
        self.email = email
        self.displayName = displayName
        self.photoUrl = photoUrl
        self.status = status
        self.lastSeen = lastSeen
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        phoneNumber = try container.decodeIfPresent(String.self, forKey: .phoneNumber)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        photoUrl = try container.decodeIfPresent(String.self, forKey: .photoUrl)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        
        if let lastSeenTimestamp = try? container.decodeIfPresent(Int64.self, forKey: .lastSeen) {
            lastSeen = Date(timeIntervalSince1970: TimeInterval(lastSeenTimestamp) / 1000.0)
        } else {
            lastSeen = nil
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(phoneNumber, forKey: .phoneNumber)
        try container.encodeIfPresent(email, forKey: .email)
        try container.encodeIfPresent(displayName, forKey: .displayName)
        try container.encodeIfPresent(photoUrl, forKey: .photoUrl)
        try container.encodeIfPresent(status, forKey: .status)
        if let lastSeen = lastSeen {
            try container.encode(Int64(lastSeen.timeIntervalSince1970 * 1000), forKey: .lastSeen)
        }
    }
}
