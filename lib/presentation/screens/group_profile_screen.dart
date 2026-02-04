import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:messenger_app/data/models/chat_model.dart';
import 'package:messenger_app/data/models/user_model.dart';
import 'package:messenger_app/data/repositories/chat_repository.dart';
import 'package:messenger_app/logic/blocs/auth_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';

class GroupProfileScreen extends StatefulWidget {
  final ChatModel chat;

  const GroupProfileScreen({super.key, required this.chat});

  @override
  State<GroupProfileScreen> createState() => _GroupProfileScreenState();
}

class _GroupProfileScreenState extends State<GroupProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _isEditingName = false;
  Map<String, UserModel>? _participants;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.chat.groupName ?? '';
    _loadParticipants();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadParticipants() async {
    final chatRepo = context.read<ChatRepository>();
    final users = await chatRepo.getUsersByIds(widget.chat.participants);
    setState(() {
      _participants = users;
    });
  }

  bool get _isAdmin {
    final currentUserId = (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
    return widget.chat.groupAdminId == currentUserId;
  }

  @override
  Widget build(BuildContext context) {
    final chatRepo = context.read<ChatRepository>();
    final currentUserId = (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
    final baseUrl = 'http://83.166.246.225:3000';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Информация о группе'),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            // Аватар группы
            CircleAvatar(
              radius: 50,
              backgroundColor: Colors.blue[300],
              child: const Icon(Icons.group, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 16),
            // Название группы
            if (_isEditingName)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.check),
                      onPressed: () async {
                        await chatRepo.updateGroupName(widget.chat.id, _nameController.text);
                        setState(() => _isEditingName = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Название группы обновлено')),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        setState(() {
                          _isEditingName = false;
                          _nameController.text = widget.chat.groupName ?? '';
                        });
                      },
                    ),
                  ],
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.chat.groupName ?? 'Групповой чат',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  if (_isAdmin)
                    IconButton(
                      icon: const Icon(Icons.edit, size: 20),
                      onPressed: () => setState(() => _isEditingName = true),
                    ),
                ],
              ),
            const SizedBox(height: 24),
            // Участники
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Участники',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_participants != null)
              ..._participants!.values.map((user) {
                final isCurrentUser = user.id == currentUserId;
                final isAdmin = user.id == widget.chat.groupAdminId;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.grey[300],
                    backgroundImage: user.photoUrl != null
                        ? CachedNetworkImageProvider('$baseUrl${user.photoUrl}')
                        : null,
                    child: user.photoUrl == null
                        ? const Icon(Icons.person, color: Colors.grey)
                        : null,
                  ),
                  title: Text(user.displayName ?? user.email ?? user.phoneNumber ?? 'Пользователь'),
                  subtitle: Text(
                    isAdmin ? 'Администратор' : 'Участник',
                    style: TextStyle(color: isAdmin ? Colors.blue : Colors.grey),
                  ),
                  trailing: _isAdmin && !isCurrentUser
                      ? IconButton(
                          icon: const Icon(Icons.remove_circle, color: Colors.red),
                          onPressed: () => _removeMember(context, chatRepo, user.id),
                        )
                      : null,
                );
              }),
            const SizedBox(height: 16),
            // Действия
            if (_isAdmin) ...[
              ElevatedButton.icon(
                onPressed: () => _addMember(context, chatRepo),
                icon: const Icon(Icons.person_add),
                label: const Text('Добавить участника'),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () => _deleteGroup(context, chatRepo),
                icon: const Icon(Icons.delete, color: Colors.red),
                label: const Text('Удалить группу', style: TextStyle(color: Colors.red)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[50],
                ),
              ),
            ],
            if (!_isAdmin)
              ElevatedButton.icon(
                onPressed: () => _leaveGroup(context, chatRepo),
                icon: const Icon(Icons.exit_to_app),
                label: const Text('Покинуть группу'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _addMember(BuildContext context, ChatRepository chatRepo) async {
    final searchController = TextEditingController();
    final selectedUsers = <String>{};

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Добавить участника'),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            height: MediaQuery.of(context).size.height * 0.6,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: searchController,
                  decoration: const InputDecoration(
                    hintText: 'Поиск пользователей',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: FutureBuilder<List<UserModel>>(
                    future: chatRepo.searchUsers(searchController.text),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final users = snapshot.data ?? [];
                      final currentUserId = (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
                      final availableUsers = users.where((u) => 
                        u.id != currentUserId && 
                        !widget.chat.participants.contains(u.id)
                      ).toList();
                      
                      return ListView.builder(
                        itemCount: availableUsers.length,
                        itemBuilder: (context, index) {
                          final user = availableUsers[index];
                          final isSelected = selectedUsers.contains(user.id);
                          return CheckboxListTile(
                            title: Text(user.displayName ?? user.email ?? user.phoneNumber ?? 'Пользователь'),
                            value: isSelected,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  selectedUsers.add(user.id);
                                } else {
                                  selectedUsers.remove(user.id);
                                }
                              });
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () async {
                for (final userId in selectedUsers) {
                  await chatRepo.addGroupMember(widget.chat.id, userId);
                }
                if (context.mounted) {
                  Navigator.pop(context);
                  _loadParticipants();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Добавлено участников: ${selectedUsers.length}')),
                  );
                }
              },
              child: const Text('Добавить'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeMember(BuildContext context, ChatRepository chatRepo, String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить участника'),
        content: const Text('Вы уверены, что хотите удалить этого участника из группы?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await chatRepo.removeGroupMember(widget.chat.id, userId);
      if (context.mounted) {
        _loadParticipants();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Участник удален')),
        );
      }
    }
  }

  Future<void> _deleteGroup(BuildContext context, ChatRepository chatRepo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить группу'),
        content: const Text('Вы уверены, что хотите удалить эту группу? Это действие нельзя отменить.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await chatRepo.deleteGroup(widget.chat.id);
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Группа удалена')),
        );
      }
    }
  }

  Future<void> _leaveGroup(BuildContext context, ChatRepository chatRepo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Покинуть группу'),
        content: const Text('Вы уверены, что хотите покинуть эту группу?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Покинуть'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final currentUserId = (context.read<AuthBloc>().state as AuthAuthenticated).user.id;
      await chatRepo.removeGroupMember(widget.chat.id, currentUserId);
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Вы покинули группу')),
        );
      }
    }
  }
}
