import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:agroplan/data/repositories/auth_repository.dart';
import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/google_auth_service.dart';
import 'package:agroplan/data/services/session_storage.dart';
import 'package:agroplan/ui/auth/view_models/auth_provider.dart';
import 'package:agroplan/ui/auth/widgets/forgot_password_screen.dart';
import 'package:agroplan/ui/auth/widgets/login_screen.dart';

class InMemorySessionStorage extends SessionStorage {
  String? savedToken;

  @override
  Future<void> saveToken(String token) async => savedToken = token;

  @override
  Future<String?> readToken() async => savedToken;

  @override
  Future<void> clearToken() async => savedToken = null;
}

class DelayedProfileApi extends ApiService {
  final response = Completer<http.Response>();
  @override
  Future<http.Response> get(Uri uri) => response.future;
}

class StuckSessionStorage extends InMemorySessionStorage {
  @override
  Future<String?> readToken() => Completer<String?>().future;
}

class OfflineSessionStorage extends InMemorySessionStorage {
  @override
  Future<Map<String, dynamic>?> readVerifiedSession(String token, String server) async =>
      {'id_pengguna': 11, 'nama': 'Petani', 'email_verified': true};
}

class OfflineAuthApi extends ApiService {
  @override
  Future<http.Response> get(Uri uri) async => throw const SocketException('offline');
}

class RejectedAuthApi extends ApiService {
  @override
  Future<http.Response> get(Uri uri) async => http.Response('{}', 401);
}

class MockAuthApiService extends ApiService {
  final List<String> paths = [];
  Object emailVerified = true;
  bool networkDown = false;

  @override
  Future<http.Response> get(Uri uri) async {
    if (networkDown) throw Exception('Jaringan terputus');
    paths.add(uri.path);
    if (uri.path.endsWith('/auth/me') && ApiService.authorizationHeaders.isNotEmpty) {
      return http.Response(
        json.encode({
          'success': true,
          'data': {
            'id_pengguna': 11,
            'nama': 'Adinda Queen',
            'email': 'adindaqueen1996@gmail.com',
            'auth_provider': 'google',
            'email_verified': emailVerified,
          },
        }),
        200,
      );
    }
    return http.Response(json.encode({'success': false}), 401);
  }

  @override
  Future<http.Response> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    paths.add(uri.path);
    final payload = body is String ? json.decode(body) as Map<String, dynamic> : {};

    if (uri.path.endsWith('/auth/register')) {
      return http.Response(
        json.encode({
          'success': true,
          'message': 'Kode OTP verifikasi telah dikirim ke email Anda.',
          'data': {
            'requires_verification': true,
            'email': payload['email'],
            'nama': payload['nama'],
          },
        }),
        201,
      );
    }

    if (uri.path.endsWith('/auth/login')) {
      return http.Response(
        json.encode({
          'success': false,
          'code': 'EMAIL_NOT_VERIFIED',
          'message': 'Email belum diverifikasi.',
        }),
        403,
      );
    }

    if (uri.path.endsWith('/auth/verify-email')) {
      return http.Response(
        json.encode({
          'success': true,
          'data': {
            'id_pengguna': 10,
            'nama': 'Adinda',
            'email': payload['email'],
            'auth_provider': 'local',
            'email_verified': true,
            'token': 'jwt-verified-token',
          },
        }),
        200,
      );
    }

    if (uri.path.endsWith('/auth/google')) {
      return http.Response(
        json.encode({
          'success': true,
          'data': {
            'id_pengguna': 11,
            'nama': 'Adinda Queen',
            'email': 'adindaqueen1996@gmail.com',
            'auth_provider': 'google',
            'email_verified': true,
            'token': 'jwt-google-token',
          },
        }),
        200,
      );
    }

    if (uri.path.endsWith('/auth/forgot-password') ||
        uri.path.endsWith('/auth/reset-password')) {
      return http.Response(
        json.encode({'success': true, 'message': 'Berhasil.', 'data': {'sent': true}}),
        200,
      );
    }

    return http.Response('{"success":false,"message":"Not found"}', 404);
  }
}

class FakeGoogleAuthService extends GoogleAuthService {
  bool signOutCalled = false;

  @override
  Future<String> signInAndGetIdToken() async => 'fake-google-id-token';

  @override
  Future<void> signOut() async {
    signOutCalled = true;
  }
}

class FailedLoginProvider extends AuthProvider {
  @override
  String? get errorMessage => 'Email atau kata sandi tidak sesuai.';

  @override
  Future<bool> login(String email, String password) async => false;

  @override
  Future<bool> loginWithGoogle() async => false;
}

void main() {
  testWidgets('pesan login hilang saat mencoba masuk kembali', (tester) async {
    final vm = FailedLoginProvider();
    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: vm,
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.enterText(find.byType(TextFormField).at(0), 'petani@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.ensureVisible(find.text('Masuk').last);
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi tidak sesuai.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi tidak sesuai.'), findsNothing);
  });

  testWidgets('pemulihan sesi yang macet tidak menahan aplikasi selamanya', (tester) async {
    final vm = AuthProvider(sessionStorage: StuckSessionStorage());
    final restoring = vm.restoreSession();
    await tester.pump(const Duration(seconds: 6));
    expect(await restoring, isFalse);
    expect(vm.isAuthenticated, isFalse);
    vm.dispose();
  });

  test('respons pemulihan yang terlambat tidak menghidupkan kembali sesi setelah logout', () async {
    final storage = InMemorySessionStorage()..savedToken = 'token-tersimpan';
    final api = DelayedProfileApi();
    final vm = AuthProvider(repository: AuthRepository(service: api), sessionStorage: storage);
    final restoring = vm.restoreSession();
    await Future<void>.delayed(Duration.zero);
    vm.logout();
    api.response.complete(http.Response(jsonEncode({'data': {'id_pengguna': 1, 'nama': 'Petani'}}), 200));
    expect(await restoring, isFalse);
    expect(vm.isAuthenticated, isFalse);
    expect(ApiService.currentToken, isNull);
    vm.dispose();
  });
  test('sesi terverifikasi dapat dibuka secara offline saat jaringan terputus', () async {
    final storage = OfflineSessionStorage()..savedToken = 'stored-token';
    final vm = AuthProvider(repository: AuthRepository(service: OfflineAuthApi()), sessionStorage: storage);
    expect(await vm.restoreSession(), isTrue);
    expect(vm.userId, 11);
    expect(vm.isOfflineSession, isTrue);
    vm.dispose();
  });

  test('sesi yang ditolak server tidak dibuka sebagai sesi offline', () async {
    final storage = OfflineSessionStorage()..savedToken = 'stored-token';
    final vm = AuthProvider(repository: AuthRepository(service: RejectedAuthApi()), sessionStorage: storage);
    expect(await vm.restoreSession(), isFalse);
    expect(vm.isOfflineSession, isFalse);
    vm.dispose();
  });
  test('Register mewajibkan verifikasi OTP sebelum isAuthenticated aktif', () async {
    final api = MockAuthApiService();
    final vm = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: FakeGoogleAuthService(),
    );

    final ok = await vm.register(
      nama: 'Adinda',
      email: 'adindaqueen1996@gmail.com',
      noTelepon: '08123456789',
      password: 'password123',
    );

    expect(ok, isTrue);
    expect(vm.requiresEmailVerification, isTrue);
    expect(vm.pendingVerificationEmail, 'adindaqueen1996@gmail.com');
    expect(vm.isAuthenticated, isFalse);
    expect(ApiService.authorizationHeaders, isEmpty);

    final verified = await vm.verifyEmail(
      email: 'adindaqueen1996@gmail.com',
      otp: '123456',
    );
    expect(verified, isTrue);
    expect(vm.isAuthenticated, isTrue);
    expect(vm.requiresEmailVerification, isFalse);
    expect(ApiService.authorizationHeaders['Authorization'], 'Bearer jwt-verified-token');

    vm.logout();
    vm.dispose();
  });

  test('Login akun belum terverifikasi mengaktifkan status requiresEmailVerification', () async {
    final api = MockAuthApiService();
    final vm = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: FakeGoogleAuthService(),
    );

    final ok = await vm.login('adindaqueen1996@gmail.com', 'password123');
    expect(ok, isFalse);
    expect(vm.isAuthenticated, isFalse);
    expect(vm.requiresEmailVerification, isTrue);
    expect(vm.pendingVerificationEmail, 'adindaqueen1996@gmail.com');
    vm.dispose();
  });

  test('loginWithGoogle menukar Google ID Token menjadi sesi JWT dan logout memanggil signOut', () async {
    final api = MockAuthApiService();
    final google = FakeGoogleAuthService();
    final vm = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: google,
    );

    final ok = await vm.loginWithGoogle();
    expect(ok, isTrue);
    expect(vm.isAuthenticated, isTrue);
    expect(vm.authProviderName, 'google');
    expect(vm.userEmail, 'adindaqueen1996@gmail.com');
    expect(api.paths.last, endsWith('/auth/google'));

    vm.logout();
    expect(google.signOutCalled, isTrue);
    expect(vm.isAuthenticated, isFalse);
    vm.dispose();
  });

  test('forgotPassword dan resetPassword memanggil endpoint backend dengan benar', () async {
    final api = MockAuthApiService();
    final vm = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: FakeGoogleAuthService(),
    );

    expect(await vm.forgotPassword(email: 'adindaqueen1996@gmail.com'), isTrue);
    expect(
      await vm.resetPassword(
        email: 'adindaqueen1996@gmail.com',
        otp: '654321',
        newPassword: 'passwordBaru123',
      ),
      isTrue,
    );
    expect(api.paths, containsAll(['/api/auth/forgot-password', '/api/auth/reset-password']));
    vm.dispose();
  });

  testWidgets('LoginScreen menampilkan tombol Masuk dengan Google dan membuka ForgotPasswordScreen', (tester) async {
    final vm = AuthProvider(
      repository: AuthRepository(service: MockAuthApiService()),
      googleAuthService: FakeGoogleAuthService(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: vm,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);

    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('Kirim Kode OTP Reset'), findsOneWidget);
  });

  test('restoreSession memulihkan sesi auto-login dari token tersimpan dan dibersihkan saat logout', () async {
    final storage = InMemorySessionStorage();
    final api = MockAuthApiService();

    // Sesi pertama: login Google menyimpan token ke SessionStorage
    final vm1 = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: FakeGoogleAuthService(),
      sessionStorage: storage,
    );
    expect(await vm1.loginWithGoogle(), isTrue);
    expect(storage.savedToken, isNotNull);

    // Simulasi aplikasi ditutup (RAM kosong, tapi storage masih punya token)
    ApiService.setToken(null);
    api.emailVerified = 1; // MySQL dapat mengembalikan TINYINT sebagai angka.
    final vm2 = AuthProvider(
      repository: AuthRepository(service: api),
      googleAuthService: FakeGoogleAuthService(),
      sessionStorage: storage,
    );
    expect(await vm2.restoreSession(), isTrue);
    expect(vm2.isAuthenticated, isTrue);
    expect(vm2.userEmail, 'adindaqueen1996@gmail.com');
    expect(vm2.emailVerified, isTrue);
    expect(ApiService.authorizationHeaders['Authorization'], 'Bearer jwt-google-token');

    // Logout menghapus token dari storage
    vm2.logout();
    expect(storage.savedToken, isNull);
    vm1.dispose();
    vm2.dispose();
  });

  test('gangguan jaringan saat restore tidak menghapus token tersimpan', () async {
    final storage = InMemorySessionStorage()..savedToken = 'token-tersimpan';
    final api = MockAuthApiService()..networkDown = true;
    final vm = AuthProvider(repository: AuthRepository(service: api), sessionStorage: storage);
    expect(await vm.restoreSession(), isFalse);
    expect(vm.isAuthenticated, isFalse);
    expect(storage.savedToken, 'token-tersimpan');
    api.networkDown = false;
    expect(await vm.restoreSession(), isTrue);
    expect(vm.isAuthenticated, isTrue);
    vm.dispose();
  });
}
