import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:messenger_app/data/models/message_model.dart';
import 'package:messenger_app/data/models/chat_model.dart';
import 'package:messenger_app/data/repositories/chat_repository.dart';
import 'package:messenger_app/logic/blocs/chat_bloc.dart';
import 'package:messenger_app/logic/blocs/auth_bloc.dart';
import 'package:messenger_app/presentation/screens/call_screen.dart';
import 'package:messenger_app/presentation/screens/user_profile_screen.dart';
import 'package:messenger_app/presentation/screens/group_profile_screen.dart';
import 'package:messenger_app/core/encryption_service.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';

class ChatDetailScreen extends StatefulWidget {
  final String chatId;
  final ChatModel? chat;
  const ChatDetailScreen({super.key, required this.chatId, this.chat});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isRecording = false;
  Map<String, dynamic>? _otherUser;
  MessageModel? _replyingTo;

  @override
  void dispose() {
    _messageController.dispose();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getApplicationDocumentsDirectory();
        final path = '${directory.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(const RecordConfig(), path: path);
        setState(() => _isRecording = true);
      }
    } catch (e) {
      debugPrint('Error starting recording: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() => _isRecording = false);
      if (path != null) {
        context.read<ChatBloc>().add(ChatMessageSent(
              chatId: widget.chatId,
              type: MessageType.audio,
              file: File(path),
            ));
      }
    } catch (e) {
      debugPrint('Error stopping recording: $e');
    }
  }

  void _playAudio(String url) async {
    await _audioPlayer.play(UrlSource('http://83.166.246.225:3000$url'));
  }

  void _playVideo(String url) {
    // TODO: Реализовать видеоплеер
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Воспроизведение видео')),
    );
  }

  void _showFullScreenImage(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: InteractiveViewer(
          child: Image.network('http://83.166.246.225:3000$url'),
        ),
      ),
    );
  }

  String _getFileName(String url) {
    final uri = Uri.parse(url);
    final segments = uri.pathSegments;
    if (segments.isNotEmpty) {
      return segments.last;
    }
    return 'Файл';
  }

  String? _getOtherUserName() {
    if (widget.chat?.isGroup == true) {
      return widget.chat?.groupName;
    }
    // TODO: Загрузить имя пользователя из репозитория
    return 'Пользователь';
  }

  String? _getOtherUserAvatar() {
    if (widget.chat?.isGroup == true) {
      return null;
    }
    // TODO: Загрузить аватар пользователя из репозитория
    return null;
  }

  void _showChatInfo(BuildContext context) async {
    if (widget.chat?.isGroup == true) {
      // Показать профиль группы
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupProfileScreen(chat: widget.chat!),
        ),
      ).then((_) => setState(() {}));
    } else {
      // Показать профиль пользователя
      final currentUserId = (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
      final otherUserId = widget.chat!.participants.firstWhere(
        (id) => id != currentUserId,
        orElse: () => '',
      );
      
      if (otherUserId.isNotEmpty) {
        final chatRepo = context.read<ChatRepository>();
        final users = await chatRepo.getUsersByIds([otherUserId]);
        final otherUser = users[otherUserId];
        
        if (otherUser != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => UserProfileScreen(user: otherUser),
            ),
          );
        }
      }
    }
  }

  void _showMessageMenu(BuildContext context, MessageModel message, bool isMe) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.type == MessageType.text)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Копировать'),
                onTap: () {
                  Navigator.pop(context);
                  Clipboard.setData(ClipboardData(
                    text: EncryptionService.decrypt(message.text ?? ''),
                  ));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Скопировано')),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Ответить'),
              onTap: () {
                Navigator.pop(context);
                setState(() {
                  _replyingTo = message;
                });
              },
            ),
            if (isMe)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Удалить', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  context.read<ChatBloc>().add(ChatMessageDeleted(
                    chatId: widget.chatId,
                    messageId: message.id,
                  ));
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showCallTypeSelection(BuildContext context) {
    final chatRepo = context.read<ChatRepository>();
    final authBloc = context.read<AuthBloc>();

    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.video_call, color: Colors.blue),
              title: const Text('Видеозвонок'),
              onTap: () {
                Navigator.pop(context);
                _initiateCall(context, chatRepo, authBloc, 'video');
              },
            ),
            ListTile(
              leading: const Icon(Icons.call, color: Colors.green),
              title: const Text('Аудиозвонок'),
              onTap: () {
                Navigator.pop(context);
                _initiateCall(context, chatRepo, authBloc, 'audio');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _initiateCall(BuildContext context, ChatRepository chatRepo, AuthBloc authBloc, String type) {
    try {
      final currentUserId = (authBloc.state as AuthAuthenticated).user.id;
      final chat = widget.chat;
      
      if (chat != null && chat.isGroup) {
        // Групповой звонок
        final participantIds = chat.participants.where((id) => id != currentUserId).toList();
        print('ChatDetailScreen: Starting group $type call with ${participantIds.length} participants');
        chatRepo.startGroupCall(participantIds, widget.chatId, type);
      } else {
        // Обычный звонок
        final participants = widget.chatId.split('_');
        final otherUserId = participants.firstWhere(
          (id) => id != currentUserId,
          orElse: () => participants.first,
        );
        print('ChatDetailScreen: Starting $type call to $otherUserId');
        chatRepo.startCall(otherUserId, widget.chatId, type);
      }
      
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CallScreen(
            channelName: widget.chatId, 
            appId: '9f3bf11c90364991926390fae2a67c92', 
            callType: type,
            isGroupCall: chat?.isGroup ?? false,
            participantIds: chat?.participants ?? [],
          ),
        ),
      );
    } catch (e) {
      print('Error starting call: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ошибка при начале звонка')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _showChatInfo(context),
          child: Row(
            children: [
              if (widget.chat?.isGroup != true)
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white,
                  backgroundImage: _getOtherUserAvatar() != null
                      ? NetworkImage('http://83.166.246.225:3000${_getOtherUserAvatar()!}')
                      : null,
                  child: _getOtherUserAvatar() == null
                      ? const Icon(Icons.person, size: 16)
                      : null,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.chat?.isGroup == true 
                    ? (widget.chat?.groupName ?? 'Групповой чат')
                    : (_getOtherUserName() ?? 'Чат'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showChatInfo(context),
          ),
          IconButton(
            icon: const Icon(Icons.videocam),
            onPressed: () => _showCallTypeSelection(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) {
                if (state is ChatInitial) {
                  context.read<ChatBloc>().add(ChatMessagesStarted(widget.chatId));
                }
                if (state is ChatMessagesLoaded) {
                  return ListView.builder(
                    reverse: true,
                    itemCount: state.messages.length,
                    itemBuilder: (context, index) {
                      final message = state.messages[index];
                      final isMe = message.senderId == (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
                      return _buildMessageItem(message, isMe);
                    },
                  );
                }
                return const Center(child: CircularProgressIndicator());
              },
            ),
          ),
          if (_replyingTo != null)
            Container(
              padding: const EdgeInsets.all(8),
              color: Colors.grey[200],
              child: Row(
                children: [
                  const Icon(Icons.reply, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _replyingTo!.text != null
                          ? EncryptionService.decrypt(_replyingTo!.text!)
                          : 'Ответ',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => setState(() => _replyingTo = null),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildMessageItem(MessageModel message, bool isMe) {
    return GestureDetector(
      onLongPress: () => _showMessageMenu(context, message, isMe),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isMe ? Colors.blue[100] : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (_replyingTo != null && _replyingTo!.id == message.id)
                Container(
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.reply, size: 16),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _replyingTo!.text != null 
                            ? EncryptionService.decrypt(_replyingTo!.text!)
                            : 'Ответ',
                          style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => setState(() => _replyingTo = null),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
            if (message.type == MessageType.text) 
              Text(EncryptionService.decrypt(message.text ?? '')),
            if (message.type == MessageType.image) 
              GestureDetector(
                onTap: () => _showFullScreenImage(message.mediaUrl!),
                child: Image.network(
                  'http://83.166.246.225:3000${message.mediaUrl!}',
                  width: 200,
                  fit: BoxFit.cover,
                ),
              ),
            if (message.type == MessageType.video)
              GestureDetector(
                onTap: () => _playVideo(message.mediaUrl!),
                child: Container(
                  width: 200,
                  height: 150,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(Icons.play_circle_filled, color: Colors.white, size: 50),
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(Icons.videocam, color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (message.type == MessageType.audio) 
              IconButton(
                icon: const Icon(Icons.play_arrow),
                onPressed: () => _playAudio(message.mediaUrl!),
              ),
            if (message.type == MessageType.file) 
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.insert_drive_file),
                  const SizedBox(width: 8),
                  Text(_getFileName(message.mediaUrl ?? '')),
                ],
              ),
            const SizedBox(height: 4),
            Text(
              DateFormat('HH:mm').format(message.timestamp),
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.attach_file),
            onSelected: (value) async {
              if (value == 'file') {
                final result = await FilePicker.platform.pickFiles(
                  type: FileType.any,
                  allowMultiple: false,
                );
                if (result != null && result.files.single.path != null) {
                  final file = File(result.files.single.path!);
                  final extension = result.files.single.extension?.toLowerCase();
                  
                  MessageType type = MessageType.file;
                  if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg'].contains(extension)) {
                    type = MessageType.image;
                  } else if (['mp4', 'mov', 'avi', 'mkv', 'webm', 'flv', 'wmv', 'm4v', '3gp'].contains(extension)) {
                    type = MessageType.video;
                  }

                  if (mounted) {
                    context.read<ChatBloc>().add(ChatMessageSent(
                      chatId: widget.chatId,
                      type: type,
                      file: file,
                    ));
                  }
                }
              } else if (value == 'image') {
                final picker = ImagePicker();
                final image = await picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                );
                if (image != null && mounted) {
                  context.read<ChatBloc>().add(ChatMessageSent(
                    chatId: widget.chatId,
                    type: MessageType.image,
                    file: File(image.path),
                  ));
                }
              } else if (value == 'video') {
                final picker = ImagePicker();
                final video = await picker.pickVideo(source: ImageSource.gallery);
                if (video != null && mounted) {
                  context.read<ChatBloc>().add(ChatMessageSent(
                    chatId: widget.chatId,
                    type: MessageType.video,
                    file: File(video.path),
                  ));
                }
              } else if (value == 'camera') {
                final picker = ImagePicker();
                final image = await picker.pickImage(source: ImageSource.camera);
                if (image != null && mounted) {
                  context.read<ChatBloc>().add(ChatMessageSent(
                    chatId: widget.chatId,
                    type: MessageType.image,
                    file: File(image.path),
                  ));
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'image', child: Row(children: [Icon(Icons.image), SizedBox(width: 8), Text('Фото из галереи')])),
              const PopupMenuItem(value: 'video', child: Row(children: [Icon(Icons.videocam), SizedBox(width: 8), Text('Видео из галереи')])),
              const PopupMenuItem(value: 'camera', child: Row(children: [Icon(Icons.camera_alt), SizedBox(width: 8), Text('Сделать фото')])),
              const PopupMenuItem(value: 'file', child: Row(children: [Icon(Icons.insert_drive_file), SizedBox(width: 8), Text('Файл')])),
            ],
          ),
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: const InputDecoration(hintText: 'Сообщение...'),
              onChanged: (val) => setState(() {}),
            ),
          ),
          if (_messageController.text.isEmpty)
            GestureDetector(
              onLongPress: _startRecording,
              onLongPressUp: _stopRecording,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Icon(Icons.mic, color: _isRecording ? Colors.red : Colors.blue),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.send),
              onPressed: () {
                final text = _messageController.text.trim();
                if (text.isNotEmpty) {
                  context.read<ChatBloc>().add(ChatMessageSent(
                    chatId: widget.chatId,
                    text: text,
                    replyToMessageId: _replyingTo?.id,
                  ));
                  _messageController.clear();
                  setState(() {
                    _replyingTo = null;
                  });
                }
              },
            ),
        ],
      ),
    );
  }
}
