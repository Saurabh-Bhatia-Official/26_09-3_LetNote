import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/text_utils.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/sidebar_navigation.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dataAsync = ref.watch(dashboardDataProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: theme.brightness == Brightness.dark
                ? 'Switch to light theme'
                : 'Switch to dark theme',
            onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, animation) => RotationTransition(
                turns: animation,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Icon(
                theme.brightness == Brightness.dark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                key: ValueKey(theme.brightness),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Metrics',
            onPressed: () => ref.invalidate(dashboardDataProvider),
          ),
        ],
      ),
      body: dataAsync.when(
        data: (data) => _buildDashboardBody(context, ref, theme, data),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading dashboard: $err')),
      ),
    );
  }

  Widget _buildDashboardBody(
    BuildContext context,
    WidgetRef ref,
    ThemeData theme,
    DashboardData data,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Banner & Quick Action
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.primaryColor.withValues(alpha: 0.85),
                  theme.colorScheme.secondary.withValues(alpha: 0.95),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: theme.primaryColor.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 620;
                return Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 18,
                  runSpacing: 16,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .12),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        AppConstants.logoIconTransparentPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                    SizedBox(
                      width: compact
                          ? constraints.maxWidth - 4
                          : (constraints.maxWidth - 240),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome to ${AppConstants.appName}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: compact ? 20 : 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your ideas are safe on this device. ${data.totalNotes} notes stored locally.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        await ref
                            .read(notesNotifierProvider.notifier)
                            .createNewNote();
                        ref
                            .read(activeTabProvider.notifier)
                            .setTab(MainViewTab.notes);
                      },
                      icon: const Icon(
                        Icons.add_rounded,
                        color: Colors.black87,
                      ),
                      label: const Text(
                        'Quick Note',
                        style: TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 28),

          // Responsive overview cards with subtle count-up animation.
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth >= 900
                  ? (constraints.maxWidth - 48) / 4
                  : constraints.maxWidth >= 560
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _buildKpiCard(
                    theme,
                    'Total Notes',
                    data.totalNotes,
                    Icons.description_outlined,
                    Colors.blueAccent,
                    cardWidth,
                  ),
                  _buildKpiCard(
                    theme,
                    'Pinned',
                    data.pinnedCount,
                    Icons.push_pin_outlined,
                    Colors.orangeAccent,
                    cardWidth,
                  ),
                  _buildKpiCard(
                    theme,
                    'Favorites',
                    data.favoritesCount,
                    Icons.star_outline_rounded,
                    Colors.pinkAccent,
                    cardWidth,
                  ),
                  _buildKpiCard(
                    theme,
                    'Open Tasks',
                    data.openChecklistsCount,
                    Icons.checklist_rounded,
                    Colors.teal,
                    cardWidth,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 22),
          _buildInsightsCard(theme, data),
          const SizedBox(height: 28),

          // Quick Create By Note Type (Section 7 PRD)
          Text(
            'CREATE BY NOTE TYPE',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: NoteType.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (ctx, i) {
                final type = NoteType.values[i];
                return InkWell(
                  onTap: () async {
                    await ref
                        .read(notesNotifierProvider.notifier)
                        .createNewNote(noteType: type);
                    ref
                        .read(activeTabProvider.notifier)
                        .setTab(MainViewTab.notes);
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 130,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(type.icon, color: theme.primaryColor, size: 24),
                        const SizedBox(height: 8),
                        Text(
                          type.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 28),

          // Recent Notes
          Text(
            'RECENT NOTES',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(height: 12),
          if (data.recentNotes.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.dividerColor),
              ),
              child: const Center(
                child: Text('No notes created yet. Click "Quick Note" above!'),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: data.recentNotes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final note = data.recentNotes[i];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        note.noteType.icon,
                        color: theme.primaryColor,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      note.title.isNotEmpty ? note.title : 'Untitled Note',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text.rich(
                      TextUtils.markdownPreviewSpan(
                        note.bodyDelta,
                        style: theme.textTheme.bodySmall,
                        highlightBackground:
                            theme.colorScheme.secondaryContainer,
                        highlightForeground:
                            theme.colorScheme.onSecondaryContainer,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: Text(
                      DateFormatter.formatRelative(note.updatedAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                    onTap: () {
                      ref.read(activeNoteIdProvider.notifier).select(note.id);
                      ref
                          .read(activeTabProvider.notifier)
                          .setTab(MainViewTab.notes);
                    },
                  ),
                );
              },
            ),
          const SizedBox(height: 28),
          Text(
            'RECENT ACTIVITY',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(height: 12),
          if (data.recentActivity.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.dividerColor),
              ),
              child: const Text(
                'Open or edit a note to start your activity timeline.',
              ),
            )
          else
            ...data.recentActivity.map((activity) {
              final opened = activity['action'] == 'opened';
              final occurredAt = DateTime.tryParse(
                activity['occurred_at'] as String? ?? '',
              );
              final title = (activity['title'] as String?)?.trim();
              final noteId = activity['note_id'] as String;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    opened ? Icons.visibility_outlined : Icons.edit_outlined,
                  ),
                  title: Text(
                    title == null || title.isEmpty ? 'Untitled note' : title,
                  ),
                  subtitle: Text(opened ? 'Opened' : 'Edited'),
                  trailing: Text(
                    occurredAt == null
                        ? ''
                        : DateFormatter.formatRelative(occurredAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.hintColor,
                    ),
                  ),
                  onTap: () {
                    ref.read(activeNoteIdProvider.notifier).select(noteId);
                    ref
                        .read(activeTabProvider.notifier)
                        .setTab(MainViewTab.notes);
                  },
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildKpiCard(
    ThemeData theme,
    String label,
    int value,
    IconData icon,
    Color accentColor,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 850),
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, child) => Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.dividerColor.withValues(alpha: .7)),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: .07),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accentColor, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      animatedValue.toInt().toString(),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.6,
                      ),
                    ),
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.hintColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInsightsCard(ThemeData theme, DashboardData data) {
    final entries = data.noteTypeCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = entries.take(5).toList();
    final maxValue = topEntries.isEmpty ? 1 : topEntries.first.value;
    const colors = [
      Color(0xFF5B67D8),
      Color(0xFF22A699),
      Color(0xFFFFA94D),
      Color(0xFFDA6C9A),
      Color(0xFF8B72CF),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withValues(alpha: .7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.auto_graph_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your notes at a glance',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'A local snapshot of the types of notes you create',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF20A779).withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 13,
                      color: Color(0xFF15956B),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'LOCAL',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15956B),
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (topEntries.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final total = topEntries.fold<int>(
                  0,
                  (sum, entry) => sum + entry.value,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 132,
                      height: 132,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 1100),
                        curve: Curves.easeOutCubic,
                        builder: (context, progress, _) => CustomPaint(
                          painter: _NoteTypeDonutPainter(
                            values: topEntries
                                .map((entry) => entry.value.toDouble())
                                .toList(),
                            colors: List.generate(
                              topEntries.length,
                              (i) => colors[i % colors.length],
                            ),
                            progress: progress,
                            trackColor: theme.dividerColor.withValues(
                              alpha: .35,
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$total',
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        height: 1,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'TOP TYPES',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.hintColor,
                                    letterSpacing: 1.1,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(topEntries.length, (index) {
                          final entry = topEntries[index];
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: index == topEntries.length - 1 ? 0 : 10,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: colors[index % colors.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entry.key[0].toUpperCase() +
                                        entry.key.substring(1),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${(entry.value / total * 100).round()}%',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Divider(
              color: theme.dividerColor.withValues(alpha: .55),
              height: 1,
            ),
            const SizedBox(height: 20),
            Text(
              'NOTE TYPE BREAKDOWN',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.hintColor,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (topEntries.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Create a few notes to see your activity infographic here.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            )
          else
            ...List.generate(topEntries.length, (index) {
              final entry = topEntries[index];
              final fraction = entry.value / maxValue;
              final color = colors[index % colors.length];
              final typeName =
                  entry.key[0].toUpperCase() + entry.key.substring(1);
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == topEntries.length - 1 ? 0 : 15,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        typeName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: fraction),
                          duration: Duration(milliseconds: 650 + index * 100),
                          curve: Curves.easeOutCubic,
                          builder: (context, progress, _) =>
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 11,
                                backgroundColor: theme.dividerColor.withValues(
                                  alpha: .45,
                                ),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  color,
                                ),
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 24,
                      child: Text(
                        '${entry.value}',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _NoteTypeDonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double progress;
  final Color trackColor;

  const _NoteTypeDonutPainter({
    required this.values,
    required this.colors,
    required this.progress,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16;
    canvas.drawCircle(center, radius, track);
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0 || values.isEmpty) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * math.pi * 2 * progress;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round;
      final gap = math.min(.055, sweep * .12);
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        paint,
      );
      start += (values[i] / total) * math.pi * 2 * progress;
    }
  }

  @override
  bool shouldRepaint(covariant _NoteTypeDonutPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.values != values ||
      oldDelegate.colors != colors ||
      oldDelegate.trackColor != trackColor;
}
