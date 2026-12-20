import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

/// Usuario autenticado en la aplicación.
class AppUser {
  final String uid;
  final String email;

  const AppUser({required this.uid, required this.email});
}

/// Excepción controlada para errores de autenticación.
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}

/// Contrato de autenticación desacoplado para permitir Firebase real y pruebas locales.
abstract class AuthService {
  Stream<AppUser?> get authStateChanges;
  AppUser? get currentUser;
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> register({required String email, required String password});
  Future<void> signOut();
}

/// Implementación real con Firebase Authentication.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AppUser?> get authStateChanges => _auth.authStateChanges().map(
        (user) => user == null
            ? null
            : AppUser(uid: user.uid, email: user.email ?? ''),
      );

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    if (user == null) return null;
    return AppUser(uid: user.uid, email: user.email ?? '');
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthFailure('No se pudo obtener el usuario autenticado.');
      }
      return AppUser(uid: user.uid, email: user.email ?? email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<AppUser> register({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthFailure('No se pudo completar el registro.');
      }
      return AppUser(uid: user.uid, email: user.email ?? email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseError(e.code));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static String _mapFirebaseError(String code) {
    return switch (code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Correo o contraseña incorrectos.',
      'invalid-email' => 'El formato del correo electrónico no es válido.',
      'email-already-in-use' => 'Ya existe una cuenta con ese correo.',
      'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
      'network-request-failed' =>
        'Sin conexión a internet. Verifica tu red e intenta de nuevo.',
      'too-many-requests' =>
        'Demasiados intentos fallidos. Espera unos minutos.',
      _ => 'Error de autenticación ($code).',
    };
  }
}

/// Implementación local de demostración y pruebas (con Cuenta A y Cuenta B precargadas).
class LocalDemoAuthService implements AuthService {
  LocalDemoAuthService({AppUser? initialUser}) : _currentUser = initialUser;

  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _currentUser;

  final Map<String, ({String uid, String password})> _accounts = {
    'estudiantea@espam.edu.ec': (uid: 'uid-cuenta-a', password: 'Password123!'),
    'estudianteb@espam.edu.ec': (uid: 'uid-cuenta-b', password: 'Password123!'),
  };

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final record = _accounts[normalized];
    if (record == null || record.password != password) {
      throw const AuthFailure('Correo o contraseña incorrectos.');
    }
    _currentUser = AppUser(uid: record.uid, email: normalized);
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<AppUser> register({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!normalized.contains('@')) {
      throw const AuthFailure('El formato del correo electrónico no es válido.');
    }
    if (password.length < 6) {
      throw const AuthFailure('La contraseña debe tener al menos 6 caracteres.');
    }
    if (_accounts.containsKey(normalized)) {
      throw const AuthFailure('Ya existe una cuenta con ese correo.');
    }
    final uid = 'uid-${_accounts.length + 1}';
    _accounts[normalized] = (uid: uid, password: password);
    _currentUser = AppUser(uid: uid, email: normalized);
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}
