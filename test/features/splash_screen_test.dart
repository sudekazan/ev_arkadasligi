import 'package:evarkadasligi/features/auth/data/auth_repository.dart';
import 'package:evarkadasligi/features/auth/data/user_repository.dart';
import 'package:evarkadasligi/features/auth/domain/app_user.dart';
import 'package:evarkadasligi/features/auth/presentation/splash_screen.dart';
import 'package:evarkadasligi/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AppLocalizations> _pump(WidgetTester tester, Stream<AppUser?> profile) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUidProvider.overrideWithValue('u1'),
      userProfileProvider.overrideWith((ref) => profile),
    ],
    child: const MaterialApp(
      locale: Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: SplashScreen(patience: Duration(seconds: 2)),
    ),
  ));
  return AppLocalizations.of(tester.element(find.byType(SplashScreen)));
}

void main() {
  testWidgets('profil gelmezse süre sonunda tekrar dene ve çıkış çıkar', (tester) async {
    final l = await _pump(tester, const Stream.empty());
    expect(find.text(l.retry), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(l.retry), findsOneWidget);
    expect(find.text(l.signOut), findsOneWidget);
  });

  testWidgets('profil hata verirse beklemeden seçenekler çıkar', (tester) async {
    final l = await _pump(tester, Stream.error(StateError('offline')));
    await tester.pump();
    expect(find.text(l.retry), findsOneWidget);
  });
}
