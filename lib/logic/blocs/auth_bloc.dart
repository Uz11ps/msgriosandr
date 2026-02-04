import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:messenger_app/data/models/user_model.dart';
import 'package:messenger_app/data/repositories/auth_repository.dart';

// Events
abstract class AuthEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class AuthStarted extends AuthEvent {}

class AuthPhoneSubmitted extends AuthEvent {
  final String phoneNumber;
  AuthPhoneSubmitted(this.phoneNumber);
  @override
  List<Object?> get props => [phoneNumber];
}

class AuthEmailSubmitted extends AuthEvent {
  final String email;
  final String password;
  final bool isRegister;
  final String? displayName;
  AuthEmailSubmitted({
    required this.email, 
    required this.password, 
    this.isRegister = false,
    this.displayName,
  });
  @override
  List<Object?> get props => [email, password, isRegister, displayName];
}

class AuthOtpSubmitted extends AuthEvent {
  final String verificationId;
  final String smsCode;
  final String? displayName;
  AuthOtpSubmitted(this.verificationId, this.smsCode, {this.displayName});
  @override
  List<Object?> get props => [verificationId, smsCode, displayName];
}

class AuthLoggedOut extends AuthEvent {}

// States
abstract class AuthState extends Equatable {
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthOtpSent extends AuthState {
  final String verificationId;
  AuthOtpSent(this.verificationId);
  @override
  List<Object?> get props => [verificationId];
}

class AuthAuthenticated extends AuthState {
  final UserModel user;
  AuthAuthenticated(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {}

class AuthFailure extends AuthState {
  final String message;
  AuthFailure(this.message);
  @override
  List<Object?> get props => [message];
}

// Bloc
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;

  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(AuthInitial()) {
    on<AuthStarted>((event, emit) async {
      final user = _authRepository.currentUser;
      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        emit(AuthUnauthenticated());
      }
    });

    on<AuthPhoneSubmitted>((event, emit) async {
      print('AuthBloc: Phone submitted: ${event.phoneNumber}');
      emit(AuthLoading());
      try {
        final result = await _authRepository.sendOtp(event.phoneNumber);
        print('AuthBloc: Result: $result');
        if (result['success'] == true) {
          print('AuthBloc: OTP sent successfully, emitting AuthOtpSent');
          emit(AuthOtpSent(event.phoneNumber));
        } else {
          final errorMessage = result['message'] ?? 'Ошибка отправки кода';
          print('AuthBloc: OTP send failed: $errorMessage');
          emit(AuthFailure(errorMessage));
        }
      } catch (e) {
        print('AuthBloc: Error: $e');
        emit(AuthFailure('Ошибка сети: ${e.toString()}'));
      }
    });

    on<AuthEmailSubmitted>((event, emit) async {
      print('AuthBloc: Email submitted: ${event.email}, isRegister: ${event.isRegister}');
      emit(AuthLoading());
      try {
        UserModel? user;
        if (event.isRegister) {
          user = await _authRepository.registerEmail(
            event.email, 
            event.password, 
            event.displayName ?? ''
          );
        } else {
          user = await _authRepository.loginEmail(event.email, event.password);
        }
        
        print('AuthBloc: User received: ${user?.id}');
        if (user != null) {
          emit(AuthAuthenticated(user));
        } else {
          emit(AuthFailure('Ошибка авторизации'));
        }
      } catch (e) {
        print('AuthBloc: Email auth error: $e');
        emit(AuthFailure(e.toString().replaceAll('Exception: ', '')));
      }
    });

    on<AuthOtpSubmitted>((event, emit) async {
      print('AuthBloc: AuthOtpSubmitted received, verificationId: ${event.verificationId}, smsCode: ${event.smsCode}, displayName: ${event.displayName}');
      emit(AuthLoading());
      try {
        final user = await _authRepository.verifyOtp(event.verificationId, event.smsCode, displayName: event.displayName);
        print('AuthBloc: verifyOtp result: ${user?.id}');
        if (user != null) {
          print('AuthBloc: Emitting AuthAuthenticated');
          emit(AuthAuthenticated(user));
        } else {
          print('AuthBloc: verifyOtp returned null, emitting AuthFailure');
          emit(AuthFailure('Неверный код. Проверьте код и попробуйте снова.'));
        }
      } catch (e) {
        print('AuthBloc: Exception in verifyOtp: $e');
        final errorMessage = e.toString().replaceAll('Exception: ', '');
        // Если пользователь не найден, это может быть регистрация
        final lowerMessage = errorMessage.toLowerCase();
        if (lowerMessage.contains('не найден') || 
            lowerMessage.contains('not found') ||
            lowerMessage.contains('пользователь не найден') ||
            lowerMessage.contains('user not found') ||
            lowerMessage.contains('номер не найден') ||
            lowerMessage.contains('требуется регистрация')) {
          emit(AuthFailure('REGISTRATION_REQUIRED: Пользователь не найден. Введите имя для регистрации.'));
        } else {
          emit(AuthFailure('Ошибка верификации: $errorMessage'));
        }
      }
    });

    on<AuthLoggedOut>((event, emit) async {
      _authRepository.signOut();
      emit(AuthUnauthenticated());
    });
  }
}

// Internal events to bridge Firebase callbacks to Bloc
class _InternalOtpSent extends AuthEvent {
  final String verificationId;
  _InternalOtpSent(this.verificationId);
}

class _InternalAuthSuccess extends AuthEvent {
  final UserModel user;
  _InternalAuthSuccess(this.user);
}

class _InternalAuthFailure extends AuthEvent {
  final String message;
  _InternalAuthFailure(this.message);
}
