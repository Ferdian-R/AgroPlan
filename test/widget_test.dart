import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:agroplan/app.dart';
import 'package:agroplan/ui/splash/widgets/splash_screen.dart';

void main() {
  testWidgets('AgroPlan smoke test - menampilkan layar Splash Screen', (WidgetTester tester) async {
    // Bangun aplikasi AgroPlan (default initialRoute: /splash)
    await tester.pumpWidget(const AgroPlanApp());
    await tester.pump();

    // Verifikasi SplashScreen aktif
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('AgroPlan smoke test - menampilkan layar Masuk', (WidgetTester tester) async {
    // Bangun aplikasi AgroPlan langsung ke /login
    await tester.pumpWidget(const AgroPlanApp(initialRoute: '/login'));
    await tester.pump();

    // Verifikasi keberadaan komponen utama layar Masuk
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.text('Belum punya akun? '), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
  });

  testWidgets('rute masuk tidak menyisakan splash tersembunyi yang dapat membuka ulang aplikasi', (tester) async {
    await tester.pumpWidget(const AgroPlanApp(initialRoute: '/login'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashScreen, skipOffstage: false), findsNothing);
    expect(find.text('Selamat datang kembali'), findsOneWidget);
  });

  testWidgets('tombol keluar menghapus navigasi lama dan membuka halaman masuk', (tester) async {
    await tester.pumpWidget(const AgroPlanApp(initialRoute: '/profil'));
    await tester.pump();
    final logout = find.text('Keluar dari akun');
    await tester.scrollUntilVisible(logout, 400, scrollable: find.byType(Scrollable).first);
    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar').last);
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.byType(SplashScreen, skipOffstage: false), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Selamat datang kembali'), findsOneWidget);
  });

  testWidgets('AgroPlan smoke test - menampilkan layar Daftar', (WidgetTester tester) async {
    // Bangun aplikasi AgroPlan langsung ke /register
    await tester.pumpWidget(const AgroPlanApp(initialRoute: '/register'));
    await tester.pump();

    // Verifikasi keberadaan komponen utama layar Daftar
    expect(find.text('Buat Akun AgroPlan'), findsOneWidget);
    expect(find.text('Nama Lengkap'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.text('Konfirmasi Kata Sandi'), findsOneWidget);
    expect(find.text('Daftar'), findsWidgets);
    expect(find.text('Sudah punya akun? '), findsOneWidget);
  });
}
