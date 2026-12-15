import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/firebase/app_error.dart';
import '../../../core/utils/legal_links.dart';
import '../../../core/widgets/feedback.dart';
import '../../household/data/household_repository.dart';
import '../data/pro_service.dart';
import '../domain/savings.dart';
import '../domain/trial.dart';

/// Store price (the only double) converted to integer minor units at once.
int _minor(Package p) => (p.storeProduct.price * 100).round();

/// Yearly saving vs 12 monthly payments; 0 when a plan is missing.
int _yearlySavePercent(List<Package> list) {
  Package? monthly;
  Package? annual;
  for (final p in list) {
    if (p.packageType == PackageType.monthly) monthly = p;
    if (p.packageType == PackageType.annual) annual = p;
  }
  if (monthly == null || annual == null) return 0;
  return savingsPercent(monthlyMinor: _minor(monthly), annualMinor: _minor(annual));
}

/// The store's plans and which of them still offer this user a free trial.
class _Offer {
  const _Offer(this.packages, this.trialIds);

  final List<Package> packages;
  final Set<String> trialIds;

  /// Trial days for [p], or null when the user gets no trial on it.
  int? trialDays(Package p) => trialIds.contains(p.storeProduct.identifier)
      ? freeTrialDays(p.storeProduct.introductoryPrice)
      : null;
}

final _offerProvider = FutureProvider.autoDispose<_Offer>((ref) async {
  final service = ref.watch(proServiceProvider);
  final packages = await service.packages();
  return _Offer(packages, await service.trialEligibleProductIds(packages));
});

/// Benefits, monthly / annual packages (prices from the store), restore.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key, required this.source});

  /// Where the paywall was opened from, for `paywall_viewed`.
  final String source;

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _busy = false;
  String? _selected;

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).paywallViewed(widget.source);
  }

  Future<void> _purchase(Package package) async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      final active = await ref.read(proServiceProvider).purchase(package);
      if (active) {
        ref.read(analyticsProvider).purchaseCompleted(package.storeProduct.identifier);
        if (mounted) {
          showMessage(context, l.proWelcome);
          context.pop();
        }
      }
    } catch (e, s) {
      if (!mounted) return;
      if (errorCodeOf(e) == AppErrorCode.cancelled) return;
      if (kDebugMode) debugPrint('purchase failed: $e');
      reportError(e, s);
      showMessage(context, l.storeUnavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      final active = await ref.read(proServiceProvider).restore();
      if (mounted) showMessage(context, active ? l.restoreSuccess : l.restoreNothing);
    } catch (e) {
      if (kDebugMode) debugPrint('restore failed: $e');
      if (mounted) showMessage(context, l.storeUnavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final isPro = ref.watch(householdIsProProvider);
    final hasOwnPro = ref.watch(userHasProProvider);
    final household = ref.watch(currentHouseholdProvider).value;
    final offer = ref.watch(_offerProvider);
    final benefits = [
      ('🏠', l.proBenefitHouseholds),
      ('🔁', l.proBenefitRecurring),
      ('🧾', l.proBenefitReceipts(ProLimits.proReceiptScans)),
      ('📊', l.proBenefitReports),
      ('📤', l.proBenefitCsv),
      ('👨‍👩‍👧', l.proBenefitShared),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l.close,
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          const ExcludeSemantics(
              child: Text('✨', style: TextStyle(fontSize: 56), textAlign: TextAlign.center)),
          Text(l.proTitle, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(l.proSubtitle, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            l.proFreeForever,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 24),
          for (final (emoji, text) in benefits)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 24))),
              title: Text(text),
            ),
          const SizedBox(height: 16),
          if (isPro || hasOwnPro)
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified),
                title: Text(l.proActive),
                subtitle: Text(l.proActiveFor(household?.name ?? '')),
              ),
            ),
          // Pro paid by a housemate: the household-count limit follows the
          // user's own subscription (CLAUDE.md, 2026-10-26), so still offer it.
          if (isPro && !hasOwnPro)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(l.proOwnPlanNote,
                  style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
            ),
          if (!hasOwnPro)
            offer.when(
              data: (offer) {
                final list = offer.packages;
                _selected ??= list.first.identifier;
                final selected = list.firstWhere((p) => p.identifier == _selected);
                final savePercent = _yearlySavePercent(list);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PackageCard(
                          package: p,
                          selected: p.identifier == _selected,
                          savePercent: savePercent,
                          trialDays: offer.trialDays(p),
                          onTap: () => setState(() => _selected = p.identifier),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _busy ? null : () => _purchase(selected),
                      child: Text(offer.trialDays(selected) != null ? l.startTrial : l.subscribe),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) {
                if (kDebugMode) debugPrint('offerings failed: $e');
                return Column(
                  children: [
                    Text(l.storeUnavailable, textAlign: TextAlign.center),
                    TextButton(
                      onPressed: () => ref.invalidate(_offerProvider),
                      child: Text(l.retry),
                    ),
                  ],
                );
              },
            ),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : _restore, child: Text(l.restorePurchases)),
          Text(l.subscriptionTerms,
              style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          // App Store 3.1.2: the paywall itself links the terms and privacy policy.
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () => launchUrl(LegalLinks.terms),
                child: Text(l.termsOfUse),
              ),
              TextButton(
                onPressed: () => launchUrl(LegalLinks.privacy),
                child: Text(l.privacyPolicy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.package,
    required this.selected,
    required this.savePercent,
    required this.trialDays,
    required this.onTap,
  });

  final Package package;
  final bool selected;

  /// Yearly saving in percent; the badge is hidden when 0.
  final int savePercent;

  /// Free trial the user still gets on this plan; null hides the line.
  final int? trialDays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final annual = package.packageType == PackageType.annual;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(annual ? l.planAnnual : l.planMonthly, style: theme.textTheme.titleMedium),
                    if (trialDays != null)
                      Text(l.trialDays(trialDays!), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(package.storeProduct.priceString, style: theme.textTheme.titleMedium),
                  if (annual && savePercent > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(l.savePercent(savePercent),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: theme.colorScheme.onPrimary)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
