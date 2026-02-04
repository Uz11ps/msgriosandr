import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:messenger_app/core/api_service.dart';
import 'package:messenger_app/logic/blocs/auth_bloc.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _statusController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  String? _photoUrl;
  bool _isLoading = false;
  bool _isLinkingEmail = false;
  bool _isLinkingPhone = false;

  @override
  void initState() {
    super.initState();
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    _nameController = TextEditingController(text: user.displayName);
    _statusController = TextEditingController(text: user.status);
    _emailController = TextEditingController(text: user.email);
    _phoneController = TextEditingController(text: user.phoneNumber);
    _photoUrl = user.photoUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _statusController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _updateProfile() async {
    setState(() => _isLoading = true);
    final api = context.read<ApiService>();
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;

    final result = await api.updateProfile(
      id: user.id,
      displayName: _nameController.text,
      status: _statusController.text,
      photoUrl: _photoUrl,
      email: _emailController.text.isNotEmpty ? _emailController.text : null,
      phoneNumber: _phoneController.text.isNotEmpty ? _phoneController.text : null,
    );

    if (result['success'] && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Профиль обновлен')),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Ошибка обновления профиля')),
      );
    }
    setState(() => _isLoading = false);
  }

  Future<void> _linkEmail() async {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Привязать почту'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Пароль'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Привязать'),
          ),
        ],
      ),
    );

    if (result == true && emailController.text.isNotEmpty && passwordController.text.isNotEmpty) {
      setState(() => _isLinkingEmail = true);
      final api = context.read<ApiService>();
      final linkResult = await api.linkEmail(emailController.text.trim(), passwordController.text);
      
      if (linkResult['success'] && mounted) {
        setState(() {
          _emailController.text = emailController.text.trim();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Почта успешно привязана')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(linkResult['message'] ?? 'Ошибка привязки почты')),
        );
      }
      setState(() => _isLinkingEmail = false);
    }
  }

  Future<void> _linkPhone() async {
    final phoneController = TextEditingController();
    String? verificationId;
    
    final step1 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Привязать телефон'),
        content: TextField(
          controller: phoneController,
          decoration: const InputDecoration(labelText: 'Номер телефона', hintText: '+79001234567'),
          keyboardType: TextInputType.phone,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Отправить код'),
          ),
        ],
      ),
    );

    if (step1 == true && phoneController.text.isNotEmpty) {
      setState(() => _isLinkingPhone = true);
      final api = context.read<ApiService>();
      final otpResult = await api.sendOtp(phoneController.text.trim());
      
      if (otpResult['success']) {
        verificationId = phoneController.text.trim();
        
        final codeController = TextEditingController();
        final step2 = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Введите код'),
            content: TextField(
              controller: codeController,
              decoration: const InputDecoration(labelText: 'Код из SMS'),
              keyboardType: TextInputType.number,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Подтвердить'),
              ),
            ],
          ),
        );

        if (step2 == true && codeController.text.isNotEmpty) {
          final linkResult = await api.linkPhone(verificationId!, codeController.text.trim());
          
          if (linkResult['success'] && mounted) {
            setState(() {
              _phoneController.text = verificationId!;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Телефон успешно привязан')),
            );
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(linkResult['message'] ?? 'Ошибка привязки телефона')),
            );
          }
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(otpResult['message'] ?? 'Ошибка отправки кода')),
        );
      }
      setState(() => _isLinkingPhone = false);
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final url = await context.read<ApiService>().uploadFile(File(image.path));
      setState(() => _photoUrl = url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _photoUrl != null 
                        ? NetworkImage('http://83.166.246.225:3000$_photoUrl') 
                        : null,
                    child: _photoUrl == null ? const Icon(Icons.camera_alt, size: 40) : null,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Имя'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _statusController,
                  decoration: const InputDecoration(labelText: 'Статус'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _emailController,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                        enabled: false,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: _linkEmail,
                      tooltip: 'Привязать почту',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _phoneController,
                        decoration: const InputDecoration(labelText: 'Телефон'),
                        keyboardType: TextInputType.phone,
                        enabled: false,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: _linkPhone,
                      tooltip: 'Привязать телефон',
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isLoading ? null : _updateProfile,
                  child: _isLoading 
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Сохранить'),
                ),
              ],
            ),
          ),
    );
  }
}
