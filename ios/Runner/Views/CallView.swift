import SwiftUI
import AVFoundation

struct CallView: View {
    let channelName: String
    let callType: String // "audio" or "video"
    let isGroupCall: Bool
    let participantIds: [String]
    let fromUserId: String? // ID пользователя, который звонит (для входящих звонков)
    let currentUserId: String? // ID текущего пользователя (для отправки call_accepted)
    @Environment(\.dismiss) var dismiss
    @StateObject private var socketService = SocketService.shared
    @State private var isMuted = false
    @State private var isConnected = false
    @State private var isIncoming: Bool // true для входящих звонков
    
    init(channelName: String, callType: String, isGroupCall: Bool = false, participantIds: [String] = [], isIncoming: Bool = false, fromUserId: String? = nil, currentUserId: String? = nil) {
        self.channelName = channelName
        self.callType = callType
        self.isGroupCall = isGroupCall
        self.participantIds = participantIds
        self.fromUserId = fromUserId
        self.currentUserId = currentUserId
        _isIncoming = State(initialValue: isIncoming)
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack {
                if callType == "video" {
                    videoCallView
                } else {
                    audioCallView
                }
                
                Spacer()
                
                callControls
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if !isIncoming {
                startCall()
            }
        }
        .onDisappear {
            endCall()
        }
        .onReceive(socketService.onCallAccepted) { acceptedData in
            // Когда получаем событие call_accepted от другого пользователя, обновляем состояние
            print("CallView: 📞 Received call_accepted event: \(acceptedData)")
            print("CallView: Current isIncoming: \(isIncoming), isConnected: \(isConnected), channelName: \(channelName)")
            
            if let acceptedChatId = acceptedData["chatId"] as? String {
                print("CallView: Accepted chatId: \(acceptedChatId), current channelName: \(channelName)")
                if acceptedChatId == channelName {
                    print("CallView: ✅ Call accepted event matches this call - setting isConnected = true")
                    isConnected = true
                    print("CallView: ✅ Connection state updated: isConnected = \(isConnected)")
                } else {
                    print("CallView: ⚠️ Call accepted event for different chat (\(acceptedChatId) != \(channelName))")
                }
            } else {
                print("CallView: ⚠️ Call accepted event missing chatId, data: \(acceptedData)")
            }
        }
    }
    
    private var videoCallView: some View {
        VStack {
            if isGroupCall {
                Text("Групповой видеозвонок")
                    .foregroundColor(.white)
                    .font(.title2)
                
                Text("Участников: \(participantIds.count + 1)")
                    .foregroundColor(.white.opacity(0.7))
            } else {
                Text(isConnected ? "Связь установлена" : "Ожидание собеседника...")
                    .foregroundColor(.white)
                    .font(.title2)
            }
        }
    }
    
    private var audioCallView: some View {
        VStack(spacing: 20) {
            Image(systemName: isGroupCall ? "person.3.fill" : "person.fill")
                .font(.system(size: 80))
                .foregroundColor(.white)
            
            if isIncoming && !isConnected {
                Text(isGroupCall ? "Входящий групповой аудиозвонок" : "Входящий аудиозвонок")
                    .foregroundColor(.white)
                    .font(.title2)
            } else {
                Text(isGroupCall ? "Групповой аудиозвонок" : (isConnected ? "Связь установлена" : "Ожидание собеседника..."))
                    .foregroundColor(.white)
                    .font(.title2)
            }
            
            if isGroupCall {
                Text("Участников: \(participantIds.count + 1)")
                    .foregroundColor(.white.opacity(0.7))
            }
        }
    }
    
    private var callControls: some View {
        HStack(spacing: 40) {
            if isIncoming && !isConnected {
                // Кнопки для входящего звонка
                Button {
                    endCall()
                    dismiss()
                } label: {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.red)
                        .clipShape(Circle())
                }
                
                Button {
                    acceptCall()
                } label: {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.green)
                        .clipShape(Circle())
                }
            } else {
                // Обычные кнопки управления звонком
                Button {
                    isMuted.toggle()
                    toggleMute()
                } label: {
                    Image(systemName: isMuted ? "mic.slash.fill" : "mic.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(isMuted ? Color.red : Color.gray.opacity(0.3))
                        .clipShape(Circle())
                }
                
                Button {
                    endCall()
                    dismiss()
                } label: {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.red)
                        .clipShape(Circle())
                }
            }
        }
        .padding(.bottom, 50)
    }
    
    private func acceptCall() {
        print("CallView: Accepting call")
        // Отправляем событие о принятии звонка
        // Используем currentUserId (кто принимает), а не fromUserId (кто звонит)
        if let currentUserId = currentUserId {
            print("CallView: Sending call_accepted with currentUserId: \(currentUserId)")
            SocketService.shared.acceptCall(chatId: channelName, from: currentUserId)
        } else {
            print("CallView: ⚠️ WARNING - currentUserId is nil, cannot send call_accepted")
        }
        isIncoming = false
        // Устанавливаем состояние "связь установлена" сразу после принятия
        isConnected = true
        startCall()
    }
    
    private func startCall() {
        // TODO: Реализовать через Agora SDK
        // Для исходящих звонков ждем события call_accepted от другого пользователя
        // Для входящих звонков состояние уже установлено в acceptCall()
        if isIncoming {
            print("CallView: Starting call (incoming call accepted)")
        } else {
            print("CallView: Starting call (outgoing call), waiting for other user to accept...")
            print("CallView: Will set isConnected=true when call_accepted event is received")
        }
    }
    
    private func endCall() {
        // TODO: Отключиться от Agora канала
        SocketService.shared.endCall(chatId: channelName)
    }
    
    private func toggleMute() {
        // TODO: Управление микрофоном через Agora SDK
    }
}
