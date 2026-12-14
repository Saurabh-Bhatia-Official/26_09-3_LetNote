import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../domain/entities/feature_entitlement.dart';
import '../../providers/plan_provider.dart';

class FeatureComparisonScreen extends ConsumerWidget {
  const FeatureComparisonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plan = ref.watch(planProvider);
    final planNotifier = ref.read(planProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Free and Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose the tools that fit your workflow',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${AppConstants.appName} keeps notes, local data, and essential offline tools available on Free. Premium is designed for advanced workflows.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Chip(
                        avatar: Icon(
                          plan == FeatureTier.premium
                              ? Icons.workspace_premium
                              : Icons.check_circle_outline,
                          size: 18,
                        ),
                        label: Text(
                          'Current plan: ${plan == FeatureTier.premium ? 'Pro' : 'Free'}',
                        ),
                      ),
                      const Spacer(),
                      SegmentedButton<FeatureTier>(
                        segments: const [
                          ButtonSegment(
                            value: FeatureTier.free,
                            label: Text('Free'),
                          ),
                          ButtonSegment(
                            value: FeatureTier.premium,
                            label: Text('Pro'),
                          ),
                        ],
                        selected: {plan},
                        onSelectionChanged: (selection) =>
                            planNotifier.select(selection.first),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Row(
                    children: [
                      const Expanded(flex: 5, child: Text('FEATURE')),
                      Expanded(
                        flex: 2,
                        child: Center(
                          child: Text(
                            'FREE',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Center(
                          child: Text(
                            'PREMIUM',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ...FeatureCatalog.features.map((feature) {
                  final included = plan == FeatureTier.premium
                      ? feature.premium
                      : feature.free;
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    feature.name,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  if (!included) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      plan == FeatureTier.free
                                          ? 'Pro only'
                                          : 'Not included',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme.colorScheme.secondary,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    feature.description,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    feature.benefit,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: _AvailabilityMark(available: feature.free),
                            ),
                            Expanded(
                              flex: 2,
                              child: _AvailabilityMark(
                                available: feature.premium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            plan == FeatureTier.premium
                ? 'Pro is active on this device. Advanced modules are unlocked; cloud services remain optional.'
                : 'Free stays offline-first forever. Choose Pro to preview advanced modules on this device.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Subscription and payment options are not connected yet. Your local notes and offline access remain available without a subscription.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AvailabilityMark extends StatelessWidget {
  const _AvailabilityMark({required this.available});

  final bool available;

  @override
  Widget build(BuildContext context) => Center(
    child: Icon(
      available ? Icons.check_circle : Icons.remove_circle_outline,
      color: available
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).disabledColor,
      semanticLabel: available ? 'Available' : 'Not included',
    ),
  );
}
