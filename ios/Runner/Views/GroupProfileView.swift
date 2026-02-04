import SwiftUI

struct GroupProfileView: View {
    let chat: ChatModel
    let currentUser: UserModel
    @ObservedObject var viewModel: ChatViewModel
    @State private var groupName: String
    @State private var isEditingName = false
    @State private var participants: [UserModel] = []
    @State private var showAddMember = false
    @Environment(\.dismiss) var dismiss
    
    init(chat: ChatModel, currentUser: UserModel, viewModel: ChatViewModel) {
        self.chat = chat
        self.currentUser = currentUser
        self.viewModel = viewModel
        _groupName = State(initialValue: chat.groupName ?? "")
    }
    
    var isAdmin: Bool {
        chat.groupAdminId == currentUser.id
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Аватар группы
                    Image(systemName: "person.3.fill")
                        .font(.system(size: 120))
                        .foregroundColor(.blue)
                        .padding(.top, 20)
                    
                    // Название группы
                    if isEditingName {
                        HStack {
                            TextField("Название группы", text: $groupName)
                                .textFieldStyle(.roundedBorder)
                            
                            Button {
                                saveGroupName()
                            } label: {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.green)
                            }
                            
                            Button {
                                cancelEditingName()
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundColor(.red)
                            }
                        }
                        .padding(.horizontal)
                    } else {
                        HStack {
                            Text(groupName)
                                .font(.title)
                                .fontWeight(.bold)
                            
                            if isAdmin {
                                Button {
                                    isEditingName = true
                                } label: {
                                    Image(systemName: "pencil")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                    
                    Divider()
                        .padding(.horizontal)
                    
                    // Участники
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Участники")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ForEach(participants) { user in
                            ParticipantRow(
                                user: user,
                                isAdmin: user.id == chat.groupAdminId,
                                isCurrentUser: user.id == currentUser.id,
                                canRemove: isAdmin && user.id != currentUser.id,
                                onRemove: {
                                    removeMember(userId: user.id)
                                }
                            )
                        }
                    }
                    .padding(.vertical)
                    
                    // Действия
                    if isAdmin {
                        VStack(spacing: 12) {
                            Button {
                                showAddMember = true
                            } label: {
                                Label("Добавить участника", systemImage: "person.badge.plus")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                            
                            Button {
                                deleteGroup()
                            } label: {
                                Label("Удалить группу", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.red)
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                        }
                        .padding(.horizontal)
                    } else {
                        Button {
                            leaveGroup()
                        } label: {
                            Label("Покинуть группу", systemImage: "rectangle.portrait.and.arrow.right")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.orange)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Информация о группе")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                loadParticipants()
            }
            .sheet(isPresented: $showAddMember) {
                AddMemberView(chat: chat, viewModel: viewModel) {
                    loadParticipants()
                }
            }
        }
    }
    
    private func loadParticipants() {
        Task {
            do {
                let users = try await viewModel.getUsersByIds(chat.participants)
                await MainActor.run {
                    participants = users
                }
            } catch {
                print("Error loading participants: \(error)")
            }
        }
    }
    
    private func saveGroupName() {
        Task {
            do {
                try await viewModel.updateGroupName(chatId: chat.id, name: groupName)
                await MainActor.run {
                    isEditingName = false
                }
            } catch {
                print("Error updating group name: \(error)")
            }
        }
    }
    
    private func cancelEditingName() {
        groupName = chat.groupName ?? ""
        isEditingName = false
    }
    
    private func removeMember(userId: String) {
        Task {
            do {
                try await viewModel.removeGroupMember(chatId: chat.id, userId: userId)
                loadParticipants()
            } catch {
                print("Error removing member: \(error)")
            }
        }
    }
    
    private func deleteGroup() {
        Task {
            do {
                try await viewModel.deleteGroup(chatId: chat.id)
                await MainActor.run {
                    dismiss()
                }
            } catch {
                print("Error deleting group: \(error)")
            }
        }
    }
    
    private func leaveGroup() {
        Task {
            do {
                try await viewModel.removeGroupMember(chatId: chat.id, userId: currentUser.id)
                await MainActor.run {
                    dismiss()
                }
            } catch {
                print("Error leaving group: \(error)")
            }
        }
    }
}

struct ParticipantRow: View {
    let user: UserModel
    let isAdmin: Bool
    let isCurrentUser: Bool
    let canRemove: Bool
    let onRemove: () -> Void
    
    var body: some View {
        HStack {
            AsyncImage(url: avatarURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Image(systemName: "person.circle.fill")
                    .foregroundColor(.gray)
            }
            .frame(width: 50, height: 50)
            .clipShape(Circle())
            
            VStack(alignment: .leading) {
                Text(user.displayName ?? "Пользователь")
                    .font(.body)
                Text(isAdmin ? "Администратор" : "Участник")
                    .font(.caption)
                    .foregroundColor(isAdmin ? .blue : .secondary)
            }
            
            Spacer()
            
            if canRemove {
                Button {
                    onRemove()
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundColor(.red)
                }
            }
        }
        .padding(.horizontal)
    }
    
    private var avatarURL: URL? {
        guard let photoUrl = user.photoUrl else { return nil }
        return URL(string: "http://83.166.246.225:3000\(photoUrl)")
    }
}

struct AddMemberView: View {
    let chat: ChatModel
    @ObservedObject var viewModel: ChatViewModel
    let onMemberAdded: () -> Void
    @State private var searchQuery = ""
    @State private var searchResults: [UserModel] = []
    @State private var selectedUsers: Set<String> = []
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                TextField("Поиск пользователей", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .onChange(of: searchQuery) { _ in
                        searchUsers()
                    }
                
                List {
                    ForEach(searchResults) { user in
                        HStack {
                            AsyncImage(url: avatarURL(for: user)) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } placeholder: {
                                Image(systemName: "person.circle.fill")
                                    .foregroundColor(.gray)
                            }
                            .frame(width: 40, height: 40)
                            .clipShape(Circle())
                            
                            Text(user.displayName ?? "Пользователь")
                            
                            Spacer()
                            
                            if selectedUsers.contains(user.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.blue)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if selectedUsers.contains(user.id) {
                                selectedUsers.remove(user.id)
                            } else {
                                selectedUsers.insert(user.id)
                            }
                        }
                    }
                }
                
                Button {
                    addMembers()
                } label: {
                    Text("Добавить (\(selectedUsers.count))")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(selectedUsers.isEmpty ? Color.gray : Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .disabled(selectedUsers.isEmpty)
                .padding()
            }
            .navigationTitle("Добавить участника")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Отмена") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func searchUsers() {
        guard !searchQuery.isEmpty else {
            searchResults = []
            return
        }
        
        Task {
            do {
                let results = try await viewModel.searchUsers(query: searchQuery)
                await MainActor.run {
                    // Фильтруем пользователей, которые уже в группе
                    searchResults = results.filter { user in
                        !chat.participants.contains(user.id)
                    }
                }
            } catch {
                print("Error searching users: \(error)")
            }
        }
    }
    
    private func addMembers() {
        Task {
            for userId in selectedUsers {
                do {
                    try await viewModel.addGroupMember(chatId: chat.id, userId: userId)
                } catch {
                    print("Error adding member: \(error)")
                }
            }
            await MainActor.run {
                onMemberAdded()
                dismiss()
            }
        }
    }
    
    private func avatarURL(for user: UserModel) -> URL? {
        guard let photoUrl = user.photoUrl else { return nil }
        return URL(string: "http://83.166.246.225:3000\(photoUrl)")
    }
}
