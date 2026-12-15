import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router.dart';
import '../../../core/firebase/app_error.dart';
import '../../../core/money/money.dart';
import '../../../core/utils/iban.dart';
import '../../../core/utils/legal_links.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/labels.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/user_repository.dart';
import '../../auth/domain/app_user.dart';
import '../../expenses/data/expense_repository.dart';
import '../../household/data/household_repository.dart';
import '../../pro/data/pro_service.dart';
import '../../reports/data/csv_export.dart';
import '../data/account_repository.dart';
import '../data/settings_controller.dart';

class _OpenBalance {
  const _OpenBalance(this.name, this.currency, this.balanceMinor);
  final String name;
  final String currency;
  final int balanceMinor;
}

/// Reads the server's `households` list; entries that do not parse are skipped.
List<_OpenBalance> _openBalances(Map<String, Object?>? details) {
  final raw = details?['households'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map &&
          item['name'] is String &&
          item['currency'] is String &&
          item['balanceMinor'] is int)
        _OpenBalance(item['name'] as String, item['currency'] as String, item['balanceMinor'] as int),
  ];
}

/// Profile, language, theme, notifications, Pro, export, sign out, deletion.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  /// Set after the server copy is fetched; until then the signed-in user from
  /// [authStateProvider] decides whether the verify row shows.
  bool? _needsVerification;

  /// True while the server deletes the account (several seconds), so the
  /// row shows progress and cannot be tapped twice.
  bool _deleting = false;

  Future<void> _callDelete({required bool force}) async {
    setState(() => _deleting = true);
    try {
      await ref.read(accountRepositoryProvider).deleteAccount(force: force);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshVerification();
  }

  /// The verified flag only changes on the server, so ask for a fresh copy
  /// once when the screen opens. `reload()` swaps in a new current user and
  /// does not re-emit the auth state, so the answer is read from the
  /// repository (the fresh current user) afterwards. Offline failures are
  /// silent (reportError skips network errors); the old state stays.
  Future<void> _refreshVerification() async {
    final user = ref.read(authStateProvider).value;
    if (!userNeedsEmailVerification(user)) return;
    try {
      await user!.reload();
    } catch (e, s) {
      reportError(e, s);
      return;
    }
    if (!mounted) return;
    setState(() => _needsVerification = ref.read(authRepositoryProvider).needsEmailVerification);
  }

  Future<void> _resendVerification(BuildContext context) async {
    final l = context.l10n;
    try {
      await ref.read(authRepositoryProvider).resendVerification();
      if (context.mounted) showMessage(context, l.verificationSent);
    } catch (e, s) {
      if (context.mounted) showError(context, e, s);
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    final l = context.l10n;
    if (!ref.read(householdIsProProvider)) {
      await context.push('${Routes.pro}?source=csv_export');
      return;
    }
    final household = ref.read(currentHouseholdProvider).value;
    if (household == null) return;
    final csv = expensesToCsv(
      expenses: ref.read(expensesProvider).value ?? const [],
      members: ref.read(memberMapProvider),
      header: [l.date, l.description, l.category, l.amount, l.paidBy, l.shares, l.note],
      categoryLabel: l.categoryName,
      deletedUserLabel: l.deletedUser,
    );
    final bytes = utf8.encode('﻿$csv'); // BOM so Excel reads UTF-8.
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'text/csv', name: 'odeselim-${household.name}.csv')],
      fileNameOverrides: ['odeselim.csv'],
      subject: l.csvSubject(household.name),
    ));
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final l = context.l10n;
    final ok = await confirm(context,
        title: l.deleteAccount, message: l.deleteAccountBody, confirmLabel: l.deleteAccount,
        destructive: true);
    if (!ok || !context.mounted) return;
    try {
      await _callDelete(force: false);
    } catch (e, s) {
      if (!context.mounted) return;
      final rows = e is AppException && e.code == AppErrorCode.balanceNotZero
          ? _openBalances(e.details)
          : const <_OpenBalance>[];
      if (rows.isEmpty) {
        showError(context, e, s);
        return;
      }
      await _confirmDeleteWithBalances(context, rows);
    }
  }

  /// Second warning: the user still has open balances, delete only if they insist.
  Future<void> _confirmDeleteWithBalances(BuildContext context, List<_OpenBalance> rows) async {
    final l = context.l10n;
    final insist = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteAccountBalanceTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.deleteAccountBalanceBody),
            const SizedBox(height: 12),
            for (final row in rows)
              Text(
                '${row.name}: ${row.balanceMinor < 0 ? l.statusOwe : l.statusOwed} '
                '${Money.format(row.balanceMinor.abs(), currency: row.currency, locale: l.localeName)}',
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.deleteAnyway),
          ),
        ],
      ),
    );
    if (insist != true || !context.mounted) return;
    try {
      await _callDelete(force: true);
    } catch (e, s) {
      if (context.mounted) showError(context, e, s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final authUser = ref.watch(authStateProvider).value;
    final profile = ref.watch(userProfileProvider).value;
    final settings = ref.watch(settingsProvider);
    final email = authUser?.email;
    final isPro = ref.watch(householdIsProProvider);
    final hasHousehold = ref.watch(currentHouseholdIdProvider) != null;
    if (profile == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final userRepo = ref.read(userRepositoryProvider);

    Future<void> setLocale(String? code) async {
      await ref.read(settingsProvider.notifier).setLocale(code);
      final effective = code ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      await userRepo.setLocale(profile.id, appLanguageFor(effective));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.tabAccount)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (_needsVerification ?? userNeedsEmailVerification(authUser))
            ListTile(
              leading: Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
              title: Text(l.verifyEmailTitle),
              subtitle: Text(l.verifyEmailBody(authUser?.email ?? '')),
              trailing: TextButton(
                onPressed: () => _resendVerification(context),
                child: Text(l.resendVerification),
              ),
            ),
          ListTile(
            leading: MemberAvatar(emoji: profile.avatarEmoji, radius: 24),
            title: Text(profile.displayName),
            subtitle: Text([
              ?email,
              if (profile.iban != null && profile.iban!.isNotEmpty) Iban.format(profile.iban!),
            ].join('\n')),
            isThreeLine: profile.iban != null && profile.iban!.isNotEmpty,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.profile),
          ),
          if (hasHousehold)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Theme.of(context).colorScheme.tertiaryContainer,
                child: ListTile(
                  leading: const Text('✨', style: TextStyle(fontSize: 28)),
                  title: Text(isPro ? l.proActive : l.goPro),
                  subtitle: Text(isPro ? l.proActiveBody : l.goProBody),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('${Routes.pro}?source=account'),
                ),
              ),
            ),
          SectionHeader(l.preferences),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l.language),
            trailing: DropdownButton<String?>(
              value: settings.localeCode,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: null, child: Text(l.systemDefault)),
                const DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
                const DropdownMenuItem(value: 'de', child: Text('Deutsch')),
              ],
              onChanged: setLocale,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: Text(l.theme),
            trailing: DropdownButton<ThemeMode>(
              value: settings.themeMode,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: ThemeMode.system, child: Text(l.systemDefault)),
                DropdownMenuItem(value: ThemeMode.light, child: Text(l.themeLight)),
                DropdownMenuItem(value: ThemeMode.dark, child: Text(l.themeDark)),
              ],
              onChanged: (m) => ref.read(settingsProvider.notifier).setThemeMode(m ?? ThemeMode.system),
            ),
          ),
          SectionHeader(l.notifications),
          for (final kind in NotificationKind.all)
            SwitchListTile(
              secondary: Icon(switch (kind) {
                NotificationKind.newExpense => Icons.receipt_long_outlined,
                NotificationKind.reminders => Icons.payments_outlined,
                NotificationKind.bills => Icons.hourglass_empty,
                _ => Icons.cleaning_services_outlined,
              }),
              title: Text(switch (kind) {
                NotificationKind.newExpense => l.notifyNewExpense,
                NotificationKind.reminders => l.notifyReminders,
                NotificationKind.bills => l.notifyBills,
                _ => l.notifyChores,
              }),
              value: profile.notificationsEnabled(kind),
              onChanged: (v) => userRepo.setNotificationPref(profile.id, kind, v),
            ),
          SectionHeader(l.data),
          if (hasHousehold) ...[
            ListTile(
              leading: const Icon(Icons.pie_chart_outline),
              title: Text(l.reports),
              onTap: () => context.push(Routes.reports),
            ),
            ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: Text(l.exportCsv),
              subtitle: isPro ? null : Text(l.proFeature),
              onTap: () => _exportCsv(context),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l.privacyPolicy),
            onTap: () => launchUrl(LegalLinks.privacy),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(l.termsOfUse),
            onTap: () => launchUrl(LegalLinks.terms),
          ),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l.signOut),
            onTap: () => ref.read(accountRepositoryProvider).signOut(),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
            title: Text(l.deleteAccount, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            trailing: _deleting
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            enabled: !_deleting,
            onTap: () => _deleteAccount(context),
          ),
        ],
      ),
    );
  }
}
