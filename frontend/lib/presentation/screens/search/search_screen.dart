import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/text_utils.dart';
import '../../providers/search_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/folders_provider.dart';
import '../../providers/tags_provider.dart';
import '../../widgets/sidebar_navigation.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(searchStateProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final searchState = ref.watch(searchStateProvider);
    final searchNotifier = ref.read(searchStateProvider.notifier);
    final searchResultsAsync = ref.watch(searchResultsProvider);
    final foldersAsync = ref.watch(foldersNotifierProvider);
    final tagsAsync = ref.watch(tagsNotifierProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 600;
    final filterLabelWidth = compact
        ? (screenWidth - 100).clamp(80.0, 180.0)
        : 260.0;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Full-Text Search',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: [
          // Search Box & Chips
          Container(
            padding: EdgeInsets.all(compact ? 12 : 18),
            color: theme.cardColor,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  autofocus: true,
                  maxLines: 1,
                  decoration: InputDecoration(
                    hintText: 'Search notes by keyword, prefix, or phrase...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              searchNotifier.setQuery('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (val) => searchNotifier.setQuery(val),
                  onSubmitted: (val) => searchNotifier.commitRecentSearch(val),
                ),
                const SizedBox(height: 12),

                // Filter Chips Row
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Book filter chip
                    foldersAsync.when(
                      data: (folders) {
                        final groups = folders
                            .where(
                              (folder) =>
                                  folder.isGroup ||
                                  folders.any(
                                    (child) =>
                                        child.parentFolderId == folder.id,
                                  ),
                            )
                            .toList();
                        final groupIds = groups
                            .map((group) => group.id)
                            .toSet();
                        final standaloneBooks = folders
                            .where(
                              (folder) =>
                                  !groupIds.contains(folder.id) &&
                                  folder.parentFolderId == null,
                            )
                            .toList();
                        final currentBook =
                            searchState.folderId == null ||
                                searchState.folderId!.isEmpty
                            ? null
                            : folders
                                  .where(
                                    (folder) =>
                                        folder.id == searchState.folderId,
                                  )
                                  .firstOrNull;
                        final currentIsGroup =
                            currentBook != null &&
                            groupIds.contains(currentBook.id);
                        final parentGroup = currentBook == null
                            ? null
                            : folders
                                  .where(
                                    (folder) =>
                                        folder.id == currentBook.parentFolderId,
                                  )
                                  .firstOrNull;
                        final bookLabel = searchState.folderId == null
                            ? 'All Books'
                            : searchState.folderId!.isEmpty
                            ? 'Unfiled notes'
                            : currentBook == null
                            ? 'All Books'
                            : currentIsGroup
                            ? 'Group · ${currentBook.name}'
                            : parentGroup == null
                            ? currentBook.name
                            : '${parentGroup.name} · ${currentBook.name}';
                        return PopupMenuButton<String?>(
                          child: Chip(
                            avatar: Icon(
                              Icons.menu_book_rounded,
                              size: 16,
                              color: theme.primaryColor,
                            ),
                            label: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: filterLabelWidth,
                              ),
                              child: Text(
                                bookLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: null,
                              child: Text('All Books'),
                            ),
                            const PopupMenuItem(
                              value: '',
                              child: Text('Unfiled notes'),
                            ),
                            if (groups.isNotEmpty) ...[
                              const PopupMenuDivider(),
                              for (final group in groups)
                                PopupMenuItem(
                                  value: group.id,
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.folder_copy_outlined,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          group.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const Text('Group'),
                                    ],
                                  ),
                                ),
                              for (final group in groups)
                                ...folders
                                    .where(
                                      (folder) =>
                                          folder.parentFolderId == group.id &&
                                          !folder.isGroup,
                                    )
                                    .map(
                                      (book) => PopupMenuItem(
                                        value: book.id,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            left: 24,
                                          ),
                                          child: Text(
                                            book.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ),
                            ],
                            if (standaloneBooks.isNotEmpty) ...[
                              const PopupMenuDivider(),
                              ...standaloneBooks.map(
                                (book) => PopupMenuItem(
                                  value: book.id,
                                  child: Text(
                                    book.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ],
                          onSelected: (fid) =>
                              searchNotifier.setFolderFilter(fid),
                        );
                      },
                      loading: () => const SizedBox.shrink(),
                      error: (e, _) => const SizedBox.shrink(),
                    ),
                    // Tag filter chip
                    tagsAsync.when(
                      data: (tags) => PopupMenuButton<String?>(
                        child: Chip(
                          avatar: Icon(
                            Icons.tag_rounded,
                            size: 16,
                            color: theme.primaryColor,
                          ),
                          label: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: filterLabelWidth,
                            ),
                            child: Text(
                              searchState.tagId == null
                                  ? 'All Tags'
                                  : tags
                                            .where(
                                              (t) => t.id == searchState.tagId,
                                            )
                                            .firstOrNull
                                            ?.name ??
                                        'Unknown Tag',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        itemBuilder: (ctx) => [
                          const PopupMenuItem(
                            value: null,
                            child: Text('All Tags'),
                          ),
                          const PopupMenuDivider(),
                          ...tags.map(
                            (t) => PopupMenuItem(
                              value: t.id,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 220,
                                ),
                                child: Text(
                                  '#${t.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ],
                        onSelected: (tid) => searchNotifier.setTagFilter(tid),
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (e, _) => const SizedBox.shrink(),
                    ),
                    // Note Type filter chip
                    PopupMenuButton<NoteType?>(
                      child: Chip(
                        avatar: Icon(
                          Icons.category_outlined,
                          size: 16,
                          color: theme.primaryColor,
                        ),
                        label: Text(
                          searchState.noteType == null
                              ? 'All Types'
                              : searchState.noteType!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: null,
                          child: Text('All Types'),
                        ),
                        const PopupMenuDivider(),
                        ...NoteType.values.map(
                          (t) => PopupMenuItem(value: t, child: Text(t.name)),
                        ),
                      ],
                      onSelected: (type) =>
                          searchNotifier.setNoteTypeFilter(type),
                    ),
                    // Include Archived toggle
                    FilterChip(
                      selected: searchState.includeArchived,
                      label: const Text(
                        'Include Archived',
                        style: TextStyle(fontSize: 12),
                      ),
                      onSelected: (val) =>
                          searchNotifier.toggleIncludeArchived(val),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        _searchController.clear();
                        searchNotifier.resetSearch();
                        FocusScope.of(context).unfocus();
                      },
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Reset'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Results area or Recent Searches
          Expanded(
            child: searchState.query.trim().isEmpty
                ? _buildRecentSearches(theme, searchState, searchNotifier)
                : searchResultsAsync.when(
                    data: (results) {
                      if (results.isEmpty) {
                        return Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 48,
                                    color: theme.hintColor,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No matching notes found for "${searchState.query}"',
                                    textAlign: TextAlign.center,
                                    softWrap: true,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Check your search query or clear filters.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final note = results[i];
                          return Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor.withValues(
                                    alpha: 0.1,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  note.noteType.icon,
                                  color: theme.primaryColor,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                note.title.isNotEmpty
                                    ? note.title
                                    : 'Untitled Note',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      TextUtils.createSnippetSpan(
                                        note.bodyDelta,
                                        searchState.query,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(height: 1.4),
                                        highlightBackground: theme
                                            .colorScheme
                                            .secondaryContainer,
                                        highlightForeground: theme
                                            .colorScheme
                                            .onSecondaryContainer,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormatter.formatRelative(
                                        note.updatedAt,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: theme.hintColor),
                                    ),
                                  ],
                                ),
                              ),
                              onTap: () {
                                searchNotifier.commitRecentSearch(
                                  searchState.query,
                                );
                                ref
                                    .read(noteFilterProvider.notifier)
                                    .setFilter(
                                      NoteFilterState(
                                        smartFilter: note.isArchived
                                            ? SmartFilter.archived
                                            : SmartFilter.all,
                                      ),
                                    );
                                ref
                                    .read(activeNoteIdProvider.notifier)
                                    .select(note.id);
                                ref
                                    .read(activeTabProvider.notifier)
                                    .setTab(MainViewTab.notes);
                              },
                            ),
                          );
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Search error: $err',
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSearches(
    ThemeData theme,
    SearchState state,
    SearchNotifier notifier,
  ) {
    if (state.recentSearches.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.manage_search_rounded, size: 54, color: theme.hintColor),
            const SizedBox(height: 12),
            Text(
              'Search your entire knowledge base',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Lightning-fast SQLite FTS5 indexes titles, content, and tags.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
          children: [
            Text(
              'RECENT SEARCHES',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: theme.hintColor,
              ),
            ),
            TextButton(
              onPressed: () => notifier.clearRecentSearches(),
              child: const Text('Clear All', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...state.recentSearches.map(
          (s) => ListTile(
            leading: const Icon(Icons.history_rounded, size: 18),
            title: Text(s, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.north_west_rounded, size: 16),
            onTap: () {
              _searchController.text = s;
              notifier.setQuery(s);
            },
          ),
        ),
      ],
    );
  }
}
