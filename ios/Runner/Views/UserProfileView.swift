import SwiftUI

struct UserProfileView: View {
    let user: UserModel
    let isCurrentUser: Bool
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Аватар
                    AsyncImage(url: avatarURL) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Image(systemName: "person.circle.fill")
                            .font(.system(size: 120))
                            .foregroundColor(.gray)
                    }
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .padding(.top, 20)
                    
                    // Имя
                    Text(user.displayName ?? "Без имени")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    // Статус
                    if let status = user.status, !status.isEmpty {
                        Text(status)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    
                    Divider()
                        .padding(.horizontal)
                    
                    // Контактная информация
                    VStack(alignment: .leading, spacing: 16) {
                        if let phone = user.phoneNumber {
                            InfoRow(icon: "phone.fill", label: "Телефон", value: phone)
                        }
                        
                        if let email = user.email {
                            InfoRow(icon: "envelope.fill", label: "Email", value: email)
                        }
                        
                        if let lastSeen = user.lastSeen {
                            InfoRow(
                                icon: "clock.fill",
                                label: "Был в сети",
                                value: formatDate(lastSeen)
                            )
                        }
                    }
                    .padding(.horizontal)
                    
                    if !isCurrentUser {
                        Button {
                            // Открыть чат с пользователем
                            dismiss()
                        } label: {
                            Label("Написать сообщение", systemImage: "message.fill")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Профиль")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var avatarURL: URL? {
        guard let photoUrl = user.photoUrl else { return nil }
        return URL(string: "http://83.166.246.225:3000\(photoUrl)")
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy HH:mm"
        return formatter.string(from: date)
    }
}

struct InfoRow: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.body)
            }
            
            Spacer()
        }
    }
}
