/// Product capabilities are described here so presentation and future billing
/// integrations share one source of truth. No payment provider is assumed.
enum FeatureTier { free, premium }

class FeatureEntitlement {
  const FeatureEntitlement({
    required this.name,
    required this.description,
    required this.free,
    required this.premium,
    required this.benefit,
  });

  final String name;
  final String description;
  final bool free;
  final bool premium;
  final String benefit;
}

class FeatureCatalog {
  FeatureCatalog._();

  static const tier = FeatureTier.free;

  static const features = <FeatureEntitlement>[
    FeatureEntitlement(
      name: 'Notes and workspaces',
      description: 'Create, organize, and keep notes on this device.',
      free: true,
      premium: true,
      benefit: 'Essential writing and offline access stay free.',
    ),
    FeatureEntitlement(
      name: 'Offline access',
      description: 'Read and edit your local content without internet.',
      free: true,
      premium: true,
      benefit: 'Your data is never subscription locked.',
    ),
    FeatureEntitlement(
      name: 'Tasks and daily planning',
      description: 'Manage tasks, dates, habits, goals, and focus sessions.',
      free: true,
      premium: true,
      benefit: 'Core productivity tools are available to everyone.',
    ),
    FeatureEntitlement(
      name: 'Local search',
      description: 'Find notes and content stored on this device.',
      free: true,
      premium: true,
      benefit: 'Search remains available offline.',
    ),
    FeatureEntitlement(
      name: 'Themes and accent colors',
      description: 'Choose a light or dark appearance and accent color.',
      free: true,
      premium: true,
      benefit: 'Basic appearance controls are included.',
    ),
    FeatureEntitlement(
      name: 'Advanced analytics',
      description: 'Review trends across habits, tasks, and focus sessions.',
      free: false,
      premium: true,
      benefit: 'See longer-term productivity patterns.',
    ),
    FeatureEntitlement(
      name: 'Advanced databases',
      description: 'Use richer database properties and saved views.',
      free: false,
      premium: true,
      benefit: 'Build more flexible personal systems.',
    ),
    FeatureEntitlement(
      name: 'Expanded templates',
      description: 'Access additional planning and project templates.',
      free: false,
      premium: true,
      benefit: 'Start specialized workflows faster.',
    ),
    FeatureEntitlement(
      name: 'Extended history and export',
      description: 'Keep longer edit history and use advanced export options.',
      free: false,
      premium: true,
      benefit: 'Recover and share more of your work.',
    ),
  ];
}
