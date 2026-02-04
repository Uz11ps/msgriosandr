import SwiftUI
import PhotosUI
import AVFoundation

struct ChatView: View {
    let chat: ChatModel
    let currentUser: UserModel
    @ObservedObject var viewModel: ChatViewModel
    @StateObject private var themeManager = ThemeManager.shared
    @StateObject private var audioRecorder = AudioRecorderService()
    @State private var messageText = ""
    @State private var replyingTo: MessageModel?
    @State private var showProfile = false
    @State private var showCallTypeSelection = false
    @State private var showMediaPicker = false
    @State private var showImagePicker = false
    @State private var showVideoPicker = false
    @State private var showFilePicker = false
    @State private var imagePickerSource: UIImagePickerController.SourceType = .photoLibrary
    @State private var selectedImage: UIImage?
    @State private var selectedVideoURL: URL?
    @State private var otherUser: UserModel?
    @State private var selectedMediaURL: URL?
    @State private var selectedMediaType: MessageType?
    @State private var showMediaViewer = false
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 0) {
            if let replyingTo = replyingTo {
                replyBanner(replyingTo)
            }
            
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        if viewModel.messages.isEmpty && !viewModel.isLoading {
                            VStack {
                                Spacer()
                                Text("Нет сообщений")
                                    .foregroundColor(.secondary)
                                    .padding()
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ForEach(viewModel.messages) { message in
                                MessageBubbleView(
                                    message: message,
                                    isMe: message.senderId == currentUser.id,
                                    onLongPress: {
                                        showMessageMenu(message: message, isMe: message.senderId == currentUser.id)
                                    },
                                    onMediaTap: { mediaURL, mediaType in
                                        if let url = URL(string: mediaURL) {
                                            selectedMediaURL = url
                                            selectedMediaType = mediaType
                                            showMediaViewer = true
                                        }
                                    }
                                )
                                .id(message.id)
                            }
                        }
                    }
                    .padding()
                }
                .onChange(of: viewModel.messages.count) { _ in
                    if let lastMessage = viewModel.messages.last {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation {
                                proxy.scrollTo(lastMessage.id, anchor: .bottom)
                            }
                        }
                    }
                }
                .onAppear {
                    if let lastMessage = viewModel.messages.last {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            proxy.scrollTo(lastMessage.id, anchor: .bottom)
                        }
                    }
                }
            }
            
            messageInputView
        }
        .preferredColorScheme(themeManager.isDarkMode ? .dark : .light)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                chatTitleView
            }
            
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    Button {
                        showProfile = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    
                    Button {
                        showCallTypeSelection = true
                    } label: {
                        Image(systemName: "video.fill")
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            print("ChatView: Loading messages for chat \(chat.id)")
            viewModel.loadMessages(chatId: chat.id)
            loadOtherUser()
        }
        .onDisappear {
            // Очищаем сообщения при закрытии чата
            viewModel.messages = []
        }
        .onChange(of: viewModel.messages.count) { count in
            print("ChatView: Messages count changed to \(count)")
            for (index, message) in viewModel.messages.enumerated() {
                print("ChatView: Message \(index): \(message.id) - \(message.text ?? "no text")")
            }
        }
        .sheet(isPresented: $showProfile) {
            if chat.isGroup {
                GroupProfileView(chat: chat, currentUser: currentUser, viewModel: viewModel)
            } else if let otherUser = otherUser {
                UserProfileView(user: otherUser, isCurrentUser: false)
            }
        }
        .confirmationDialog("Тип звонка", isPresented: $showCallTypeSelection, titleVisibility: .visible) {
            Button("Видеозвонок") {
                startCall(type: "video")
            }
            Button("Аудиозвонок") {
                startCall(type: "audio")
            }
            Button("Отмена", role: .cancel) {}
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(sourceType: imagePickerSource) { image in
                sendImage(image)
            }
        }
        .sheet(isPresented: $showVideoPicker) {
            VideoPicker { url in
                sendVideo(url)
            }
        }
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                sendFile(url)
            }
        }
        .fullScreenCover(isPresented: $showCallView) {
            CallView(
                channelName: chat.id,
                callType: callType,
                isGroupCall: chat.isGroup,
                participantIds: chat.participants.filter { $0 != currentUser.id },
                isIncoming: false,
                currentUserId: currentUser.id
            )
        }
        .fullScreenCover(isPresented: $showMediaViewer) {
            if let mediaURL = selectedMediaURL, let mediaType = selectedMediaType {
                Group {
                    switch mediaType {
                    case .image:
                        ImageViewer(imageURL: mediaURL)
                    case .video:
                        VideoPlayerView(videoURL: mediaURL)
                    case .audio:
                        AudioPlayerView(audioURL: mediaURL)
                    case .file:
                        FileViewer(fileURL: mediaURL, fileName: mediaURL.lastPathComponent)
                    default:
                        EmptyView()
                    }
                }
            }
        }
    }
    
    private var chatTitle: String {
        if chat.isGroup {
            return chat.groupName ?? "Группа"
        } else {
            return otherUser?.displayName ?? "Чат"
        }
    }
    
    private var chatTitleView: some View {
        Button {
            if !chat.isGroup, let otherUser = otherUser {
                showProfile = true
            }
        } label: {
            HStack {
                if !chat.isGroup, let otherUser = otherUser {
                    AsyncImage(url: avatarURL(for: otherUser)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Image(systemName: "person.circle.fill")
                            .foregroundColor(.gray)
                    }
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                    
                    Text(otherUser.displayName ?? "Чат")
                        .foregroundColor(.primary)
                } else {
                    Text(chatTitle)
                        .foregroundColor(.primary)
                }
            }
        }
        .disabled(chat.isGroup)
    }
    
    private func avatarURL(for user: UserModel) -> URL? {
        guard let photoUrl = user.photoUrl else { return nil }
        return URL(string: "http://83.166.246.225:3000\(photoUrl)")
    }
    
    private func loadOtherUser() {
        if !chat.isGroup {
            let otherUserId = chat.participants.first { $0 != currentUser.id } ?? chat.participants.first ?? ""
            Task {
                do {
                    let user = try await ApiService.shared.getUserById(otherUserId)
                    await MainActor.run {
                        otherUser = user
                    }
                } catch {
                    print("Error loading other user: \(error)")
                }
            }
        }
    }
    
    private func replyBanner(_ message: MessageModel) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Ответ на:")
                    .font(.caption)
                Text(EncryptionService.decrypt(message.text ?? ""))
                    .font(.subheadline)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                replyingTo = nil
            } label: {
                Image(systemName: "xmark")
            }
        }
        .padding()
        .background(Color.gray.opacity(0.2))
    }
    
    private var messageInputView: some View {
        VStack(spacing: 0) {
            if audioRecorder.isRecording {
                recordingView
            } else {
                HStack(spacing: 8) {
                    // Кнопка прикрепления
                    Menu {
                        Button {
                            imagePickerSource = .photoLibrary
                            showImagePicker = true
                        } label: {
                            Label("Фото из галереи", systemImage: "photo")
                        }
                        
                        Button {
                            showVideoPicker = true
                        } label: {
                            Label("Видео из галереи", systemImage: "video")
                        }
                        
                        Button {
                            imagePickerSource = .camera
                            showImagePicker = true
                        } label: {
                            Label("Сделать фото", systemImage: "camera")
                        }
                        
                        Button {
                            showFilePicker = true
                        } label: {
                            Label("Файл", systemImage: "doc")
                        }
                    } label: {
                        Image(systemName: "paperclip")
                            .foregroundColor(.blue)
                    }
                    
                    TextField("Сообщение", text: $messageText)
                        .textFieldStyle(.roundedBorder)
                    
                    if messageText.isEmpty {
                        // Кнопка микрофона (нажатие и удержание для записи)
                        Button {
                            // Обработка через gesture
                        } label: {
                            Image(systemName: "mic.fill")
                                .foregroundColor(audioRecorder.isRecording ? .red : .blue)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { gesture in
                                    if gesture.translation.height == 0 && !audioRecorder.isRecording {
                                        startRecording()
                                    }
                                }
                                .onEnded { _ in
                                    if audioRecorder.isRecording {
                                        stopRecording()
                                    }
                                }
                        )
                    } else {
                        Button {
                            sendMessage()
                        } label: {
                            Image(systemName: "paperplane.fill")
                                .foregroundColor(.blue)
                        }
                    }
                }
                .padding()
            }
        }
    }
    
    private var recordingView: some View {
        HStack {
            Image(systemName: "waveform")
                .foregroundColor(.red)
            
            Text(formatDuration(audioRecorder.recordingDuration))
                .font(.headline)
                .foregroundColor(.red)
                .monospacedDigit()
            
            Spacer()
            
            Button {
                cancelRecording()
            } label: {
                Text("Отмена")
                    .foregroundColor(.red)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
            }
            
            Button {
                stopRecording()
            } label: {
                Text("Отправить")
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .cornerRadius(8)
            }
        }
        .padding()
        .background(Color.red.opacity(0.1))
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private func startRecording() {
        guard !audioRecorder.isRecording else {
            print("ChatView: Already recording, skipping")
            return
        }
        print("ChatView: Starting recording...")
        Task {
            do {
                let url = try await audioRecorder.startRecording()
                await MainActor.run {
                    print("ChatView: Started recording to \(url)")
                }
            } catch {
                await MainActor.run {
                    print("ChatView: Error starting recording: \(error)")
                }
            }
        }
    }
    
    private func stopRecording() {
        guard audioRecorder.isRecording else { return }
        print("ChatView: Stopping recording...")
        
        audioRecorder.stopRecording { audioURL in
            guard let url = audioURL else {
                print("ChatView: Recording failed or was cancelled")
                return
            }
            
            print("ChatView: Recording finished, file: \(url.path)")
            
            // Проверяем размер файла
            if let fileAttributes = try? FileManager.default.attributesOfItem(atPath: url.path),
               let fileSize = fileAttributes[.size] as? Int64 {
                print("ChatView: Audio file size: \(fileSize) bytes")
                
                if fileSize < 100 {
                    print("ChatView: ERROR - File too small (\(fileSize) bytes), not sending")
                    return
                }
            }
            
            Task { @MainActor in
                // Используем viewModel напрямую, так как это struct
                self.viewModel.sendMessage(
                    chatId: self.chat.id,
                    text: nil,
                    type: .audio,
                    fileData: try? Data(contentsOf: url),
                    fileName: url.lastPathComponent
                )
            }
        }
    }
    
    private func cancelRecording() {
        print("ChatView: Cancelling recording...")
        audioRecorder.cancelRecording()
    }
    
    private func sendMessage() {
        guard !messageText.isEmpty else { return }
        
        viewModel.sendMessage(
            chatId: chat.id,
            text: messageText,
            replyToMessageId: replyingTo?.id
        )
        
        messageText = ""
        replyingTo = nil
    }
    
    private func sendImage(_ image: UIImage?) {
        guard let image = image, let imageData = image.jpegData(compressionQuality: 0.8) else { return }
        viewModel.sendMessage(
            chatId: chat.id,
            text: nil,
            type: .image,
            fileData: imageData,
            fileName: "image_\(Date().timeIntervalSince1970).jpg"
        )
    }
    
    private func sendVideo(_ url: URL?) {
        guard let url = url, let videoData = try? Data(contentsOf: url) else { return }
        viewModel.sendMessage(
            chatId: chat.id,
            text: nil,
            type: .video,
            fileData: videoData,
            fileName: url.lastPathComponent
        )
    }
    
    private func sendAudio(_ url: URL) {
        do {
            let audioData = try Data(contentsOf: url)
            print("ChatView: Reading audio file, size: \(audioData.count) bytes")
            
            // Принимаем файл даже если он маленький (для коротких записей 1-3 секунды)
            if audioData.count == 0 {
                print("ChatView: ERROR - Audio file is empty, not sending")
                return
            }
            
            print("ChatView: Sending audio file with size: \(audioData.count) bytes")
            viewModel.sendMessage(
                chatId: chat.id,
                text: nil,
                type: .audio,
                fileData: audioData,
                fileName: url.lastPathComponent
            )
        } catch {
            print("ChatView: Error reading audio file: \(error)")
        }
    }
    
    private func sendFile(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        guard let fileData = try? Data(contentsOf: url) else { return }
        viewModel.sendMessage(
            chatId: chat.id,
            text: nil,
            type: .file,
            fileData: fileData,
            fileName: url.lastPathComponent
        )
    }
    
    private func showMessageMenu(message: MessageModel, isMe: Bool) {
        // Показываем меню действий с сообщением
        // Реализуется через ActionSheet или контекстное меню
    }
    
    @State private var showCallView = false
    @State private var callType: String = "video"
    
    private func startCall(type: String) {
        callType = type
        if chat.isGroup {
            let participantIds = chat.participants.filter { $0 != currentUser.id }
            SocketService.shared.startGroupCall(participantIds: participantIds, chatId: chat.id, type: type)
        } else {
            let otherUserId = chat.participants.first { $0 != currentUser.id } ?? ""
            SocketService.shared.startCall(toUserId: otherUserId, chatId: chat.id, type: type)
        }
        showCallView = true
    }
}

struct MessageBubbleView: View {
    let message: MessageModel
    let isMe: Bool
    let onLongPress: () -> Void
    let onMediaTap: (String, MessageType) -> Void
    
    var body: some View {
        HStack {
            if isMe {
                Spacer()
            }
            
            VStack(alignment: isMe ? .trailing : .leading, spacing: 4) {
                if let text = message.text {
                    Text(EncryptionService.decrypt(text))
                        .padding()
                        .background(isMe ? Color.blue : Color.gray.opacity(0.2))
                        .foregroundColor(isMe ? .white : .primary)
                        .cornerRadius(16)
                }
                
                if let mediaUrl = message.mediaUrl {
                    let fullUrl = mediaUrl.hasPrefix("http") ? mediaUrl : "http://83.166.246.225:3000\(mediaUrl)"
                    
                    if message.type == .image {
                        Button {
                            onMediaTap(fullUrl, .image)
                        } label: {
                            AsyncImage(url: URL(string: fullUrl)) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                            } placeholder: {
                                ProgressView()
                            }
                            .frame(maxWidth: 200, maxHeight: 200)
                            .cornerRadius(8)
                        }
                    } else if message.type == .video {
                        Button {
                            onMediaTap(fullUrl, .video)
                        } label: {
                            VideoThumbnailView(url: fullUrl)
                        }
                    } else if message.type == .audio {
                        AudioMessageView(url: fullUrl)
                    } else if message.type == .file {
                        Button {
                            onMediaTap(fullUrl, .file)
                        } label: {
                            FileMessageView(url: fullUrl)
                        }
                    }
                }
                
                Text(formatDate(message.timestamp))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: UIScreen.main.bounds.width * 0.7, alignment: isMe ? .trailing : .leading)
            .onLongPressGesture {
                onLongPress()
            }
            
            if !isMe {
                Spacer()
            }
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

struct VideoThumbnailView: View {
    let url: String
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.black)
                .frame(width: 200, height: 150)
            
            Image(systemName: "play.circle.fill")
                .font(.system(size: 50))
                .foregroundColor(.white)
            
            Text("Видео")
                .font(.caption)
                .foregroundColor(.white)
                .padding(.top, 60)
        }
    }
}

struct AudioMessageView: View {
    let url: String
    @StateObject private var playerManager = AudioPlayerManager()
    
    var body: some View {
        HStack(spacing: 12) {
            Button {
                playerManager.togglePlayback()
            } label: {
                Image(systemName: playerManager.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
            }
            
            Image(systemName: "waveform")
                .foregroundColor(.blue)
                .font(.caption)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Голосовое сообщение")
                    .font(.subheadline)
                
                if playerManager.duration > 0 {
                    HStack {
                        Text(formatTime(playerManager.currentTime))
                            .font(.caption2)
                            .monospacedDigit()
                        
                        ProgressView(value: playerManager.currentTime, total: playerManager.duration)
                            .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                        
                        Text(formatTime(playerManager.duration))
                            .font(.caption2)
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding()
        .background(Color.gray.opacity(0.2))
        .cornerRadius(8)
        .onAppear {
            playerManager.setupPlayer(url: url)
        }
        .onDisappear {
            playerManager.cleanup()
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

class AudioPlayerManager: NSObject, ObservableObject {
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var durationObserver: NSKeyValueObservation?
    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var audioFile: AVAudioFile?
    private var eqUnit: AVAudioUnitEQ?
    private var retryCount = 0
    private let maxRetries = 2
    
    func setupPlayer(url: String) {
        guard let audioURL = URL(string: url) else {
            print("AudioPlayerManager: Invalid URL: \(url)")
            return
        }
        
        print("AudioPlayerManager: Setting up player with URL: \(audioURL)")
        retryCount = 0
        
        // Загружаем файл локально перед воспроизведением
        Task {
            // Пытаемся загрузить файл с повторными попытками
            var data: Data?
            var attempts = 0
            let maxAttempts = 8 // Увеличиваем количество попыток
            
            while attempts < maxAttempts {
                attempts += 1
                // Увеличиваем задержку: 2, 3, 4, 5, 6, 7, 8, 9 секунд
                let delay = UInt64(attempts + 1) * 1_000_000_000
                try? await Task.sleep(nanoseconds: delay)
                
                do {
                    // Загружаем файл в память
                    let (fileData, response) = try await URLSession.shared.data(from: audioURL)
                    
                    guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                        print("AudioPlayerManager: Attempt \(attempts) - Failed to download file, status: \((response as? HTTPURLResponse)?.statusCode ?? 0)")
                        continue
                    }
                    
                    print("AudioPlayerManager: Attempt \(attempts) - File downloaded, size: \(fileData.count) bytes")
                    
                    // Проверяем, что файл не пустой и имеет разумный размер (больше 100 байт для аудио)
                    if fileData.count < 100 {
                        print("AudioPlayerManager: File too small (\(fileData.count) bytes), likely not uploaded yet. Retrying...")
                        continue
                    }
                    
                    // Проверяем, что это действительно аудио файл (начинается с правильных байтов для M4A)
                    if fileData.count > 4 {
                        let header = fileData.prefix(4)
                        // M4A файлы обычно начинаются с определенных байтов
                        // Если файл слишком мал или начинается с HTML (например, "<htm"), это ошибка
                        if let headerString = String(data: header, encoding: .utf8), headerString.hasPrefix("<") {
                            print("AudioPlayerManager: File appears to be HTML/error page, not audio. Retrying...")
                            continue
                        }
                    }
                    
                    data = fileData
                    break
                } catch {
                    print("AudioPlayerManager: Attempt \(attempts) - Error downloading file: \(error)")
                    if attempts >= maxAttempts {
                        print("AudioPlayerManager: Max attempts reached, giving up")
                        return
                    }
                }
            }
            
            guard let fileData = data else {
                print("AudioPlayerManager: Failed to download file after \(maxAttempts) attempts")
                return
            }
            
            do {
                // Сохраняем временно локально
                let tempDir = FileManager.default.temporaryDirectory
                let tempFile = tempDir.appendingPathComponent("\(UUID().uuidString).m4a")
                try fileData.write(to: tempFile)
                print("AudioPlayerManager: File saved to: \(tempFile)")
                
                await MainActor.run {
                    // Создаем AVPlayerItem из локального файла
                    let playerItem = AVPlayerItem(url: tempFile)
                    self.player = AVPlayer(playerItem: playerItem)
                    
                    // Устанавливаем категорию аудио сессии
                    do {
                        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
                        try AVAudioSession.sharedInstance().setActive(true)
                        
                        // Увеличиваем громкость - устанавливаем на максимум
                        self.player?.volume = 1.0
                        print("AudioPlayerManager: Player setup complete, volume: \(self.player?.volume ?? 0)")
                    } catch {
                        print("AudioPlayerManager: Error setting audio session: \(error)")
                    }
                    
                    // Отслеживаем статус загрузки
                    playerItem.addObserver(self, forKeyPath: "status", options: [.new], context: nil)
                    
                    // Получаем длительность
                    self.durationObserver = playerItem.observe(\.duration, options: [.new]) { [weak self] item, _ in
                        DispatchQueue.main.async {
                            if item.duration.isValid && item.duration.seconds.isFinite {
                                self?.duration = item.duration.seconds
                                print("AudioPlayerManager: Duration set to \(item.duration.seconds) seconds")
                            }
                        }
                    }
                    
                    // Отслеживаем время воспроизведения
                    self.timeObserver = self.player?.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
                        self?.currentTime = time.seconds
                        if let duration = self?.player?.currentItem?.duration.seconds, duration.isFinite {
                            self?.duration = duration
                        }
                    }
                    
                    // Обработка окончания воспроизведения
                    NotificationCenter.default.addObserver(
                        self,
                        selector: #selector(self.playerDidFinishPlaying),
                        name: .AVPlayerItemDidPlayToEndTime,
                        object: playerItem
                    )
                    
                    // Обработка ошибок загрузки
                    NotificationCenter.default.addObserver(
                        self,
                        selector: #selector(self.playerItemFailedToPlay),
                        name: .AVPlayerItemFailedToPlayToEndTime,
                        object: playerItem
                    )
                }
            } catch {
                print("AudioPlayerManager: Error downloading file: \(error)")
            }
        }
    }
    
    func togglePlayback() {
        guard let player = player else {
            print("AudioPlayerManager: Player is nil")
            return
        }
        
        guard let playerItem = player.currentItem else {
            print("AudioPlayerManager: Player item is nil")
            return
        }
        
        if isPlaying {
            player.pause()
            isPlaying = false
            print("AudioPlayerManager: Playback paused")
        } else {
            // Проверяем статус перед воспроизведением
            if playerItem.status == .failed {
                print("AudioPlayerManager: Cannot play - player item failed")
                if let error = playerItem.error {
                    print("AudioPlayerManager: Error: \(error.localizedDescription)")
                }
                return
            }
            
            if playerItem.status != .readyToPlay {
                print("AudioPlayerManager: Player item not ready, status: \(playerItem.status.rawValue)")
                // Ждем готовности
                return
            }
            
            // Устанавливаем громкость на максимум
            player.volume = 1.0
            
            // Устанавливаем категорию аудио сессии для воспроизведения
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                print("AudioPlayerManager: Error setting audio session for playback: \(error)")
            }
            
            print("AudioPlayerManager: Starting playback")
            player.play()
            isPlaying = true
        }
    }
    
    @objc private func playerDidFinishPlaying() {
        DispatchQueue.main.async {
            print("AudioPlayerManager: Playback finished")
            self.isPlaying = false
            self.currentTime = 0
            self.player?.seek(to: .zero)
        }
    }
    
    @objc private func playerItemFailedToPlay() {
        DispatchQueue.main.async {
            print("AudioPlayerManager: Player item failed to play")
            self.isPlaying = false
        }
    }
    
    
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "status", let playerItem = object as? AVPlayerItem {
            DispatchQueue.main.async {
                switch playerItem.status {
                case .readyToPlay:
                    print("AudioPlayerManager: Player item ready to play")
                    let duration = playerItem.duration.seconds
                    if duration.isFinite {
                        self.duration = duration
                    }
                    // Если уже пытались воспроизвести, но не было готово, запускаем сейчас
                    if self.isPlaying {
                        self.player?.play()
                    }
                case .failed:
                    let errorDescription = playerItem.error?.localizedDescription ?? "unknown"
                    print("AudioPlayerManager: Player item failed: \(errorDescription)")
                    if let error = playerItem.error as NSError? {
                        print("AudioPlayerManager: Error code: \(error.code), domain: \(error.domain)")
                        print("AudioPlayerManager: Error userInfo: \(error.userInfo)")
                    }
                    self.isPlaying = false
                case .unknown:
                    print("AudioPlayerManager: Player item status unknown")
                @unknown default:
                    break
                }
            }
        } else {
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
        }
    }
    
    func cleanup() {
        player?.pause()
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        if let playerItem = player?.currentItem {
            playerItem.removeObserver(self, forKeyPath: "status")
        }
        durationObserver?.invalidate()
        player = nil
        NotificationCenter.default.removeObserver(self)
    }
    
    deinit {
        cleanup()
    }
}

struct FileMessageView: View {
    let url: String
    
    var body: some View {
        HStack {
            Image(systemName: "doc.fill")
                .foregroundColor(.blue)
            
            VStack(alignment: .leading) {
                Text(URL(string: url)?.lastPathComponent ?? "Файл")
                    .font(.subheadline)
                    .lineLimit(1)
                
                if url.hasSuffix(".pdf") {
                    Text("PDF документ")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Image(systemName: "arrow.down.circle.fill")
                .foregroundColor(.blue)
        }
        .padding()
        .background(Color.gray.opacity(0.2))
        .cornerRadius(8)
    }
}

// Вспомогательные View для выбора медиа
struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage?) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onImagePicked: onImagePicked)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImagePicked: (UIImage?) -> Void
        
        init(onImagePicked: @escaping (UIImage?) -> Void) {
            self.onImagePicked = onImagePicked
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            let image = info[.originalImage] as? UIImage
            onImagePicked(image)
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onImagePicked(nil)
            picker.dismiss(animated: true)
        }
    }
}

struct VideoPicker: UIViewControllerRepresentable {
    let onVideoPicked: (URL?) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.mediaTypes = ["public.movie"]
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onVideoPicked: onVideoPicked)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onVideoPicked: (URL?) -> Void
        
        init(onVideoPicked: @escaping (URL?) -> Void) {
            self.onVideoPicked = onVideoPicked
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            let videoURL = info[.mediaURL] as? URL
            onVideoPicked(videoURL)
            picker.dismiss(animated: true)
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onVideoPicked(nil)
            picker.dismiss(animated: true)
        }
    }
}
