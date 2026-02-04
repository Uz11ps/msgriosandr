import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:messenger_app/logic/blocs/auth_bloc.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  
  String? _verificationId;
  String? _phoneNumber;
  bool _isEmailAuth = false;
  bool _isRegister = false;
  bool _isShowingRegistrationDialog = false;

  void _resetState() {
    setState(() {
      _verificationId = null;
      _phoneNumber = null;
      _isEmailAuth = false;
      _isRegister = false;
      _isShowingRegistrationDialog = false;
      _otpController.clear();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        print('AuthScreen listener: $state');
        if (state is AuthOtpSent) {
          print('AuthScreen: AuthOtpSent received, verificationId: ${state.verificationId}');
          setState(() {
            _verificationId = state.verificationId; // verificationId содержит номер телефона
            _phoneNumber = state.verificationId; // Сохраняем номер телефона для верификации
            _isEmailAuth = false;
            print('AuthScreen: setState called, _verificationId: $_verificationId, _phoneNumber: $_phoneNumber');
          });
          print('AuthScreen: State updated after setState, _verificationId: $_verificationId, _phoneNumber: $_phoneNumber');
        } else if (state is AuthFailure) {
          print('AuthScreen: AuthFailure received: ${state.message}');
          // Если требуется регистрация, показываем диалог для ввода имени
          final message = state.message.toLowerCase();
          final isRegistrationRequired = state.message.contains('REGISTRATION_REQUIRED') ||
              message.contains('не найден') ||
              message.contains('not found') ||
              message.contains('пользователь не найден') ||
              message.contains('user not found') ||
              message.contains('номер не найден') ||
              message.contains('требуется регистрация');
          
          if (isRegistrationRequired) {
            // Показываем диалог регистрации только если мы на экране OTP
            if (_verificationId != null || _phoneNumber != null) {
              // Не показываем диалог повторно, если он уже открыт
              if (!_isShowingRegistrationDialog) {
                _isShowingRegistrationDialog = true;
                _showRegistrationDialog(context);
              }
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message.replaceAll('REGISTRATION_REQUIRED: ', '')),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message.replaceAll('REGISTRATION_REQUIRED: ', '')),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else if (state is AuthAuthenticated) {
          print('AuthScreen: AuthAuthenticated received, user: ${state.user.id}');
          _resetState();
        } else if (state is AuthLoading) {
          print('AuthScreen: AuthLoading received');
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEmailAuth 
            ? (_isRegister ? 'Регистрация' : 'Вход по почте') 
            : 'Вход по номеру'
          ),
        ),
        body: BlocBuilder<AuthBloc, AuthState>(
          buildWhen: (previous, current) {
            // Перестраиваем при любом изменении состояния
            return true;
          },
          builder: (context, state) {
            print('AuthScreen builder: state=$state, _verificationId=$_verificationId, _phoneNumber=$_phoneNumber, _isEmailAuth=$_isEmailAuth');
            
            if (state is AuthLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is AuthAuthenticated) {
              return const Center(child: Text('Успешный вход!'));
            }

            if (!_isEmailAuth) {
              // Показываем экран ввода OTP если состояние AuthOtpSent
              if (state is AuthOtpSent) {
                print('AuthScreen builder: Showing OTP input (AuthOtpSent state)');
                // Сохраняем номер из состояния
                final phoneFromState = state.verificationId;
                return _buildOtpInput(phoneNumber: phoneFromState);
              }
              // Также показываем если номер уже сохранен (для случая перестроения виджета)
              final savedPhone = _phoneNumber ?? _verificationId;
              if (savedPhone != null) {
                print('AuthScreen builder: Showing OTP input (saved phone number: $savedPhone)');
                return _buildOtpInput(phoneNumber: savedPhone);
              }
              print('AuthScreen builder: Showing phone input');
              return _buildPhoneInput(key: const ValueKey('phone_input_screen'));
            } else {
              return _buildEmailInput();
            }
          },
        ),
      ),
    );
  }

  Widget _buildPhoneInput({Key? key}) {
    return SingleChildScrollView(
      key: key,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            const Icon(
              Icons.phone_android,
              size: 80,
              color: Colors.blue,
            ),
            const SizedBox(height: 32),
            const Text(
              'Вход по номеру телефона',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Введите номер телефона для получения кода',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Номер телефона',
                hintText: '+79001234567',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handlePhoneSubmit(),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _handlePhoneSubmit,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Получить код',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isEmailAuth = true;
                      _isRegister = false;
                    });
                  },
                  child: const Text('Войти по почте'),
                ),
                const SizedBox(width: 8),
                const Text('•', style: TextStyle(color: Colors.grey)),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isEmailAuth = true;
                      _isRegister = true;
                    });
                  },
                  child: const Text('Регистрация'),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
  
  void _handlePhoneSubmit() {
    var phone = _phoneController.text.trim();
    print('AuthScreen: Получить код нажата, phone: $phone');
    
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите номер телефона')),
      );
      return;
    }
    
    // Нормализуем номер телефона - добавляем + если его нет
    if (!phone.startsWith('+')) {
      // Если номер начинается с 7 или 8 (российский формат), заменяем на +7
      if (phone.startsWith('7')) {
        phone = '+$phone';
      } else if (phone.startsWith('8')) {
        phone = '+7${phone.substring(1)}';
      } else {
        // Для других стран добавляем + если номер не начинается с +
        phone = '+$phone';
      }
    }
    
    print('AuthScreen: Нормализованный номер: $phone');
    print('AuthScreen: Отправка события AuthPhoneSubmitted');
    context.read<AuthBloc>().add(AuthPhoneSubmitted(phone));
  }

  Widget _buildOtpInput({String? phoneNumber}) {
    // Используем переданный номер или сохраняем его в состояние
    final phoneToUse = phoneNumber ?? _phoneNumber ?? _verificationId;
    
    // Сохраняем номер в состояние если он передан
    if (phoneNumber != null && phoneNumber != _phoneNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _phoneNumber = phoneNumber;
            _verificationId = phoneNumber;
          });
        }
      });
    }
    
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (phoneToUse != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Text(
                'Номер: $phoneToUse',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          TextField(
            controller: _otpController,
            decoration: const InputDecoration(
              labelText: 'Код из SMS',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              final code = _otpController.text.trim();
              final currentPhone = phoneToUse ?? _phoneNumber ?? _verificationId;
              
              print('AuthScreen: Войти нажата');
              print('  - code: $code');
              print('  - phoneToUse: $phoneToUse');
              print('  - currentPhone: $currentPhone');
              print('  - _phoneNumber: $_phoneNumber');
              print('  - _verificationId: $_verificationId');
              
              if (code.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Введите код из SMS')),
                );
                return;
              }
              
              if (currentPhone == null || currentPhone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Ошибка: номер телефона не найден')),
                );
                print('AuthScreen: Ошибка - номер телефона не найден');
                return;
              }
              
              print('AuthScreen: Отправка события AuthOtpSubmitted с phone: $currentPhone, code: $code');
              context.read<AuthBloc>().add(AuthOtpSubmitted(currentPhone, code));
            },
            child: const Text('Войти'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              setState(() {
                _verificationId = null;
                _phoneNumber = null;
                _otpController.clear();
              });
              context.read<AuthBloc>().add(AuthLoggedOut());
            },
            child: const Text('Изменить номер'),
          ),
        ],
      ),
    );
  }

  void _showRegistrationDialog(BuildContext context) {
    final nameController = TextEditingController();
    
    // Сохраняем текущие значения перед показом диалога
    final savedCode = _otpController.text.trim();
    final savedPhone = _phoneNumber ?? _verificationId;
    
    print('AuthScreen: _showRegistrationDialog - savedCode: $savedCode, savedPhone: $savedPhone');
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return WillPopScope(
          onWillPop: () async {
            setState(() {
              _isShowingRegistrationDialog = false;
            });
            return true;
          },
          child: AlertDialog(
            title: const Text('Регистрация'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Этот номер телефона не зарегистрирован. Введите ваше имя для регистрации:'),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Имя',
                      border: OutlineInputBorder(),
                      hintText: 'Введите ваше имя',
                    ),
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    onSubmitted: (value) {
                      // При нажатии Enter на клавиатуре
                      if (value.trim().isNotEmpty) {
                        _performRegistration(dialogContext, nameController, savedCode, savedPhone);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Номер: ${savedPhone ?? "не указан"}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Код из SMS: ${savedCode.isNotEmpty ? savedCode : "не введен"}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  setState(() {
                    _isShowingRegistrationDialog = false;
                  });
                  _resetState();
                },
                child: const Text('Отмена'),
              ),
              ElevatedButton(
                onPressed: () {
                  _performRegistration(dialogContext, nameController, savedCode, savedPhone);
                },
                child: const Text('Зарегистрироваться'),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      setState(() {
        _isShowingRegistrationDialog = false;
      });
    });
  }
  
  void _performRegistration(BuildContext context, TextEditingController nameController, String savedCode, String? savedPhone) {
    final name = nameController.text.trim();
    
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите имя')),
      );
      return;
    }
    
    if (savedPhone == null || savedPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ошибка: номер телефона не найден')),
      );
      print('AuthScreen: Ошибка - номер телефона не найден');
      return;
    }
    
    // Проверяем код - если он пустой, используем текущий из поля ввода
    String codeToUse = savedCode;
    if (codeToUse.isEmpty) {
      codeToUse = _otpController.text.trim();
    }
    
    if (codeToUse.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ошибка: код не найден. Пожалуйста, введите код из SMS.')),
      );
      print('AuthScreen: Ошибка - код не найден');
      Navigator.of(context).pop(); // Закрываем диалог регистрации
      setState(() {
        _isShowingRegistrationDialog = false;
      });
      return;
    }
    
    print('AuthScreen: Выполнение регистрации');
    print('  - phone: $savedPhone');
    print('  - code: $codeToUse');
    print('  - name: $name');
    
    Navigator.of(context).pop(); // Закрываем диалог
    setState(() {
      _isShowingRegistrationDialog = false;
    });
    
    // Показываем индикатор загрузки
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Регистрация...'),
        duration: Duration(seconds: 2),
      ),
    );
    
    // Отправляем событие с именем для регистрации
    // Важно: используем тот же код, который был введен пользователем
    context.read<AuthBloc>().add(AuthOtpSubmitted(savedPhone, codeToUse, displayName: name));
  }

  Widget _buildEmailInput() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_isRegister) ...[
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Имя',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.email),
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) {
              if (_isRegister && _nameController.text.isEmpty) {
                FocusScope.of(context).requestFocus(FocusNode());
              } else {
                // Фокус на поле пароля будет установлен автоматически при нажатии Enter
              }
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordController,
            decoration: const InputDecoration(
              labelText: 'Пароль',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.lock),
            ),
            obscureText: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleEmailSubmit(),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _handleEmailSubmit,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text(
                _isRegister ? 'Зарегистрироваться' : 'Войти',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _isRegister = !_isRegister;
                    if (!_isRegister) {
                      _nameController.clear();
                    }
                  });
                },
                child: Text(_isRegister ? 'Уже есть аккаунт? Войти' : 'Нет аккаунта? Регистрация'),
              ),
              const Text('•', style: TextStyle(color: Colors.grey)),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isEmailAuth = false;
                    _isRegister = false;
                  });
                },
                child: const Text('Войти по номеру'),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  void _handleEmailSubmit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();
    
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите email')),
      );
      return;
    }
    
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите пароль')),
      );
      return;
    }
    
    if (_isRegister && name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите имя')),
      );
      return;
    }
    
    context.read<AuthBloc>().add(AuthEmailSubmitted(
      email: email, 
      password: password,
      isRegister: _isRegister,
      displayName: name,
    ));
  }
}
