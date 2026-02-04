import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'http://83.166.246.225:3000';
  String? _token;

  String? get token => _token;

  void setToken(String token) => _token = token;

  Future<Map<String, dynamic>> sendOtp(String phoneNumber) async {
    try {
      print('ApiService: Sending OTP to $phoneNumber...');
      
      // Пробуем разные форматы номера
      final phoneFormats = [
        phoneNumber, // Исходный формат
        phoneNumber.replaceAll('+', ''), // Без +
        phoneNumber.replaceAll(RegExp(r'[^\d]'), ''), // Только цифры
      ];
      
      // Убираем дубликаты
      final uniqueFormats = phoneFormats.toSet().toList();
      
      for (final phoneFormat in uniqueFormats) {
        print('ApiService: Trying phone format: $phoneFormat');
        
        try {
          final response = await http.post(
            Uri.parse('$baseUrl/api/auth/send-otp'),
            body: jsonEncode({'phoneNumber': phoneFormat}),
            headers: {'Content-Type': 'application/json'},
          ).timeout(const Duration(seconds: 10));
          
          print('ApiService: Response status: ${response.statusCode}');
          print('ApiService: Response body: ${response.body}');
          
          // Парсим ответ независимо от статуса
          Map<String, dynamic> data;
          try {
            data = jsonDecode(response.body);
          } catch (e) {
            print('ApiService: Failed to parse response: $e');
            continue; // Пробуем следующий формат
          }
          
          if (response.statusCode == 200 && data['success'] == true) {
            print('ApiService: Success with format: $phoneFormat');
            return data;
          }
          
          // Если это последний формат, возвращаем ошибку
          if (phoneFormat == uniqueFormats.last) {
            final errorMessage = data['message'] ?? 'Ошибка сервера: ${response.statusCode}';
            return {'success': false, 'message': errorMessage};
          }
        } catch (e) {
          print('ApiService: Error with format $phoneFormat: $e');
          // Продолжаем пробовать другие форматы
          continue;
        }
      }
      
      // Если все форматы не сработали
      return {
        'success': false,
        'message': 'Не удалось отправить SMS. Проверьте номер телефона и попробуйте еще раз.'
      };
    } catch (e) {
      print('ApiService: Error sending OTP: $e');
      return {'success': false, 'message': 'Ошибка сети: ${e.toString()}'};
    }
  }

  Future<Map<String, dynamic>> registerPhone(String phoneNumber, String code, String displayName) async {
    try {
      print('ApiService: registerPhone - phone: $phoneNumber, code: $code, name: $displayName');
      
      // Пробуем endpoint для регистрации по телефону
      final body = <String, dynamic>{
        'phoneNumber': phoneNumber,
        'code': code,
        'displayName': displayName.trim(),
        'name': displayName.trim(),
      };
      
      print('ApiService: Registration request body: ${jsonEncode(body)}');
      
      // Пробуем разные endpoints для регистрации
      final endpoints = [
        '$baseUrl/api/auth/register-phone',
        '$baseUrl/api/auth/phone-register',
        '$baseUrl/api/auth/register',
      ];
      
      for (final endpoint in endpoints) {
        try {
          print('ApiService: Trying registration endpoint: $endpoint');
          final response = await http.post(
            Uri.parse(endpoint),
            body: jsonEncode(body),
            headers: {'Content-Type': 'application/json'},
          ).timeout(const Duration(seconds: 15));
          
          print('ApiService: Registration response status: ${response.statusCode}');
          print('ApiService: Registration response body: ${response.body}');
          
          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            if (data['success'] == true) {
              if (data['token'] != null) {
                _token = data['token'];
                print('ApiService: Registration successful, token saved');
              }
              return data;
            }
          }
        } catch (e) {
          print('ApiService: Error with endpoint $endpoint: $e');
          continue;
        }
      }
      
      // Если отдельные endpoints не сработали, пробуем verify-otp с displayName
      print('ApiService: Registration endpoints failed, trying verify-otp with displayName');
      return await verifyOtp(phoneNumber, code, displayName: displayName);
    } catch (e) {
      print('ApiService: Error in registerPhone: $e');
      return {'success': false, 'message': 'Ошибка регистрации: ${e.toString()}'};
    }
  }

  Future<Map<String, dynamic>> verifyOtp(String phoneNumber, String code, {String? displayName}) async {
    try {
      print('ApiService: Verifying OTP for $phoneNumber, code: $code, displayName: $displayName');
      
      // Формируем тело запроса
      final body = <String, dynamic>{
        'phoneNumber': phoneNumber, 
        'code': code,
      };
      
      // Добавляем имя для регистрации (пробуем разные варианты ключей)
      if (displayName != null && displayName.isNotEmpty) {
        final trimmedName = displayName.trim();
        // Пробуем разные варианты ключей, которые может ожидать сервер
        body['displayName'] = trimmedName;
        body['name'] = trimmedName;
        body['username'] = trimmedName;
        print('ApiService: Registration mode - adding name fields: $trimmedName');
      }
      
      print('ApiService: Request body: ${jsonEncode(body)}');
      print('ApiService: Sending POST to: $baseUrl/api/auth/verify-otp');
      
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/verify-otp'),
        body: jsonEncode(body),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));
      
      print('ApiService: Response status: ${response.statusCode}');
      print('ApiService: Response headers: ${response.headers}');
      print('ApiService: Response body: ${response.body}');
      
      // Парсим ответ
      Map<String, dynamic> data;
      try {
        data = jsonDecode(response.body);
      } catch (e) {
        print('ApiService: Failed to parse JSON response: $e');
        return {
          'success': false,
          'message': 'Неверный формат ответа сервера: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}'
        };
      }
      
      if (response.statusCode != 200) {
        print('ApiService: Non-200 status code: ${response.statusCode}');
        final errorMessage = data['message'] ?? 'Ошибка сервера: ${response.statusCode}';
        print('ApiService: Error message: $errorMessage');
        return {
          'success': false,
          'message': errorMessage
        };
      }
      
      print('ApiService: Parsed response data: $data');
      
      if (data['success'] == true) {
        if (data['token'] != null) {
          _token = data['token'];
          print('ApiService: Token saved: $_token');
        }
        print('ApiService: Verification successful');
      } else {
        print('ApiService: Verification failed: ${data['message']}');
      }
      return data;
    } catch (e, stackTrace) {
      print('ApiService: Error verifying OTP: $e');
      print('ApiService: Stack trace: $stackTrace');
      return {'success': false, 'message': 'Ошибка сети: ${e.toString()}'};
    }
  }

  Future<Map<String, dynamic>> loginEmail(String email, String password) async {
    try {
      print('ApiService: Logging in with $email...');
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/email-login'),
        body: jsonEncode({'email': email, 'password': password}),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      print('ApiService: Login response: $data');
      if (data['success'] == true && data['token'] != null) {
        _token = data['token'];
        print('ApiService: Token saved to _token: $_token');
      }
      return data;
    } catch (e) {
      print('ApiService: Login error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> registerEmail(String email, String password, String displayName) async {
    try {
      print('ApiService: Registering with $email...');
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/email-register'),
        body: jsonEncode({
          'email': email, 
          'password': password, 
          'displayName': displayName
        }),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      print('ApiService: Register response: $data');
      if (data['success'] == true && data['token'] != null) {
        _token = data['token'];
        print('ApiService: Token saved to _token: $_token');
      }
      return data;
    } catch (e) {
      print('ApiService: Register error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<dynamic>> searchUsers(String query) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/users/search?query=$query'),
      headers: {'Authorization': 'Bearer $_token'},
    );
    return jsonDecode(response.body);
  }

  Future<Map<String, dynamic>> createChat(List<String> participants) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/chats/create'),
      body: jsonEncode({'participants': participants}),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token'
      },
    );
    return jsonDecode(response.body);
  }

  Future<Map<String, dynamic>> createGroupChat(List<String> participants, String groupName, String adminId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/chats/group'),
      body: jsonEncode({
        'participants': participants,
        'groupName': groupName,
        'adminId': adminId,
      }),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token'
      },
    );
    return jsonDecode(response.body);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String id,
    String? displayName,
    String? status,
    String? photoUrl,
    String? email,
    String? phoneNumber,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/update'),
      body: jsonEncode({
        'id': id,
        'displayName': displayName,
        'status': status,
        'photoUrl': photoUrl,
        'email': email,
        'phoneNumber': phoneNumber,
      }),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token'
      },
    );
    return jsonDecode(response.body);
  }

  Future<Map<String, dynamic>> linkEmail(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/link-email'),
      body: jsonEncode({'email': email, 'password': password}),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token'
      },
    );
    return jsonDecode(response.body);
  }

  Future<Map<String, dynamic>> linkPhone(String phoneNumber, String code) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/link-phone'),
      body: jsonEncode({'phoneNumber': phoneNumber, 'code': code}),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token'
      },
    );
    return jsonDecode(response.body);
  }

  Future<String?> uploadFile(File file) async {
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/upload'));
    request.files.add(await http.MultipartFile.fromPath('file', file.path));
    var response = await request.send();
    if (response.statusCode == 200) {
      final resBody = await response.stream.bytesToString();
      return jsonDecode(resBody)['url'];
    }
    return null;
  }
}
