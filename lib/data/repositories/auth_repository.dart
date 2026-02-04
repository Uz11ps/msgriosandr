import 'package:messenger_app/core/api_service.dart';
import 'package:messenger_app/data/models/user_model.dart';

class AuthRepository {
  final ApiService _apiService;
  UserModel? _currentUser;

  AuthRepository({required ApiService apiService}) : _apiService = apiService;

  UserModel? get currentUser => _currentUser;

  Future<Map<String, dynamic>> sendOtp(String phoneNumber) async {
    final result = await _apiService.sendOtp(phoneNumber);
    return result;
  }

  Future<UserModel?> verifyOtp(String phoneNumber, String code, {String? displayName}) async {
    print('AuthRepository: verifyOtp called with phoneNumber: $phoneNumber, code: $code, displayName: $displayName');
    
    // Если указано имя, это регистрация - используем специальный метод
    final isRegistration = displayName != null && displayName.isNotEmpty;
    print('AuthRepository: isRegistration: $isRegistration');
    
    Map<String, dynamic> result;
    if (isRegistration) {
      // Используем метод регистрации
      result = await _apiService.registerPhone(phoneNumber, code, displayName!);
    } else {
      // Обычная верификация для входа
      result = await _apiService.verifyOtp(phoneNumber, code);
    }
    
    print('AuthRepository: Result: $result');
    
    if (result['success'] == true) {
      if (result['token'] != null) {
        _apiService.setToken(result['token']);
        print('AuthRepository: Token saved');
      }
      if (result['user'] != null) {
        _currentUser = UserModel.fromMap(result['user']);
        print('AuthRepository: User ${isRegistration ? "registered" : "authenticated"}: ${_currentUser?.id}');
        return _currentUser;
      } else {
        print('AuthRepository: User data is null in response');
        // При регистрации user может быть null, но success = true
        if (isRegistration) {
          throw Exception('Регистрация завершена, но данные пользователя не получены. Попробуйте войти снова.');
        }
        return null;
      }
    } else {
      final errorMessage = result['message'] ?? 'Ошибка верификации кода';
      print('AuthRepository: Operation failed: $errorMessage');
      
      // При регистрации с именем не должно быть ошибки "не найден"
      if (isRegistration) {
        throw Exception('Ошибка регистрации: $errorMessage');
      }
      
      // Проверяем, является ли это ошибкой "пользователь не найден" (только для входа)
      final lowerMessage = errorMessage.toLowerCase();
      if (lowerMessage.contains('не найден') || 
          lowerMessage.contains('not found') ||
          lowerMessage.contains('пользователь не найден') ||
          lowerMessage.contains('user not found') ||
          lowerMessage.contains('номер не найден')) {
        throw Exception('Пользователь не найден. Требуется регистрация.');
      }
      throw Exception(errorMessage);
    }
  }

  Future<UserModel?> loginEmail(String email, String password) async {
    final result = await _apiService.loginEmail(email, password);
    if (result['success']) {
      if (result['token'] != null) {
        _apiService.setToken(result['token']);
      }
      _currentUser = UserModel.fromMap(result['user']);
      return _currentUser;
    }
    throw Exception(result['message'] ?? 'Ошибка входа');
  }

  Future<UserModel?> registerEmail(String email, String password, String displayName) async {
    final result = await _apiService.registerEmail(email, password, displayName);
    if (result['success']) {
      if (result['token'] != null) {
        _apiService.setToken(result['token']);
      }
      _currentUser = UserModel.fromMap(result['user']);
      return _currentUser;
    }
    throw Exception(result['message'] ?? 'Ошибка регистрации');
  }

  void signOut() {
    _currentUser = null;
    _apiService.setToken('');
  }
}
