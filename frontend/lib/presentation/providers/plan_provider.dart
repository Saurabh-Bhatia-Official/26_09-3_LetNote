import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/feature_entitlement.dart';
import 'security_provider.dart';

/// Persists and exposes the active plan tier (`free` or `premium`).
///
/// The stored value is authoritative when present; otherwise the app runs on
/// the free tier. Nothing here assumes a payment provider, so switching tiers
/// works the same for real accounts and the offline demo.
class PlanNotifier extends Notifier<FeatureTier> {
  @override
  FeatureTier build() {
    _restore();
    return FeatureCatalog.tier;
  }

  Future<void> _restore() async {
    final stored = await ref.read(securityRepositoryProvider).getPlanTier();
    final tier = stored == FeatureTier.premium.name
        ? FeatureTier.premium
        : FeatureTier.free;
    if (tier != state) state = tier;
  }

  Future<void> select(FeatureTier tier) async {
    await ref.read(securityRepositoryProvider).setPlanTier(tier.name);
    state = tier;
  }
}

final planProvider = NotifierProvider<PlanNotifier, FeatureTier>(
  PlanNotifier.new,
);
