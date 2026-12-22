import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/recipe_cards.dart';
import '../genie/genie_flow.dart';

enum _Shelf { saved, history }

enum _SourceFilter {
  all('All', null),
  video('Videos', SourceKind.video),
  photo('Photos', SourceKind.photo),
  mood('Moods', SourceKind.mood);

  const _SourceFilter(this.label, this.kind);
  final String label;
  final SourceKind? kind;
}

/// Saved recipes and recently opened ones, synced from Firestore.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  _Shelf _shelf = _Shelf.saved;
  _SourceFilter _filter = _SourceFilter.all;
  String _query = '';

  List<RecipeRecord> _items(AppState app) {
    final list = _shelf == _Shelf.saved ? app.saved : app.history;
    final q = _query.trim().toLowerCase();
    return list.where((rec) {
      final r = rec.recipe;
      if (_filter.kind != null && r.source.kind != _filter.kind) return false;
      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          r.cuisine.toLowerCase().contains(q) ||
          r.tags.any((t) => t.toLowerCase().contains(q)) ||
          r.ingredients.any((i) => i.ingredient.name.toLowerCase().contains(q)) ||
          (r.source.creator?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> _actions(RecipeRecord rec) async {
    final app = context.appRead;
    final r = rec.recipe;
    final saved = app.isSaved(r.id);
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(r.title),
        actions: [
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, 'open'), child: const Text('Open recipe')),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(saved ? 'Remove from saved' : 'Save to library'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('Delete recipe'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'open':
        await openRecipe(context, r);
      case 'save':
        await app.toggleSave(r);
        if (mounted) showToast(context, saved ? 'Removed from saved' : 'Saved', icon: CupertinoIcons.heart_fill);
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Delete this recipe?',
          message: 'It will be removed from your saved list and history on all your devices.',
          action: 'Delete',
          destructive: true,
        );
        if (ok) await app.removeRecipe(r.id);
    }
  }

  Future<void> _clearHistory() async {
    final ok = await confirm(
      context,
      title: 'Clear history?',
      message: 'Recipes you\'ve saved stay in your library.',
      action: 'Clear',
      destructive: true,
    );
    if (ok && mounted) {
      await context.appRead.clearHistory();
      if (mounted) showToast(context, 'History cleared', icon: CupertinoIcons.trash);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final items = _items(app);
    final source = _shelf == _Shelf.saved ? app.saved : app.history;

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Library'),
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
            trailing: _shelf == _Shelf.history && app.history.isNotEmpty
                ? CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _clearHistory,
                    child: Text('Clear', style: T.body.copyWith(color: Brand.orange)),
                  )
                : null,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, 0),
            sliver: SliverList.list(children: [
              CupertinoSearchTextField(
                placeholder: 'Recipes, ingredients, creators',
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<_Shelf>(
                  groupValue: _shelf,
                  onValueChanged: (v) => setState(() => _shelf = v ?? _shelf),
                  children: {
                    _Shelf.saved: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text('Saved${app.saved.isEmpty ? '' : ' · ${app.saved.length}'}'),
                    ),
                    _Shelf.history: const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Recent')),
                  },
                ),
              ),
              const SizedBox(height: 12),
            ]),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Insets.page),
                children: [
                  for (final f in _SourceFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Pill(label: f.label, dense: true, selected: f == _filter, onTap: () => setState(() => _filter = f)),
                    ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          if (!app.libraryLoaded)
            const SliverFillRemaining(hasScrollBody: false, child: Center(child: CupertinoActivityIndicator()))
          else if (source.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: Insets.tabBarClearance),
                child: _shelf == _Shelf.saved
                    ? EmptyState(
                        icon: CupertinoIcons.heart,
                        title: 'No saved recipes yet',
                        message: 'Tap the heart on any recipe to keep it here, synced to your account.',
                        action: 'Find a recipe',
                        onAction: () => openCapture(context),
                      )
                    : const EmptyState(
                        icon: CupertinoIcons.clock,
                        title: 'Nothing here yet',
                        message: 'Recipes you open will show up here so you can find them again.',
                      ),
              ),
            )
          else if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: Insets.tabBarClearance),
                child: EmptyState(
                  icon: CupertinoIcons.search,
                  title: 'No matches',
                  message: _query.isEmpty ? 'Nothing in this category yet.' : 'Try a different word or filter.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, Insets.tabBarClearance + 10),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.74,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) => GestureDetector(
                  onLongPress: () => _actions(items[i]),
                  child: RecipeTile(record: items[i], onTap: () => openRecipe(context, items[i].recipe)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
