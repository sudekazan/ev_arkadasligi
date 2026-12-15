import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/feedback.dart';
import '../../settings/data/account_repository.dart';
import '../data/auth_repository.dart';
import '../data/user_repository.dart';

/// Shown while the sign-in state and the profile load. If the profile does
/// not arrive (first launch offline, or creating it failed), the spinner
/// gives way to a retry and, when signed in, a way out instead of waiting
/// forever. The router leaves this screen as soon as the profile loads.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.patience = const Duration(seconds: 15)});

  /// How long to wait before offering retry and sign-out.
  final Duration patience;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.patience, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  void _retry() {
    setState(() => _slow = false);
    ref.invalidate(userProfileProvider);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final failed = ref.watch(userProfileProvider).hasError;
    final signedIn = ref.watch(currentUidProvider) != null;
    if (!_slow && !failed) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final l = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 16),
                Text(l.errorNetwork, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(onPressed: _retry, child: Text(l.retry)),
                if (signedIn)
                  TextButton(
                    onPressed: () => ref.read(accountRepositoryProvider).signOut(),
                    child: Text(l.signOut),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
