import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/genie_service.dart';
import '../../services/place_finder.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';

/// Shops for missing ingredients and restaurants for a dish (F6).
/// Location is read only when this screen opens or refreshes (BR5); results
/// come from Gemini grounded on Google Maps, and Google Maps sources are shown
/// with every result as the grounding terms require.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({
    super.key,
    this.standalone = false,
    this.initialKind = PlaceKind.shop,
    this.dish,
    this.missing = const [],
  });

  final bool standalone;
  final PlaceKind initialKind;
  final Recipe? dish;
  final List<RecipeIngredient> missing;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  late PlaceKind _kind = widget.initialKind;
  SearchArea? _area;
  LocationStatus? _locStatus;
  bool _locating = false;
  bool _loading = false;
  GenieException? _error;
  final Map<PlaceKind, PlaceResult> _results = {};
  bool _anyRestaurant = false;
  final _areaC = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void dispose() {
    _areaC.dispose();
    super.dispose();
  }

  List<RecipeIngredient> get _missing => widget.missing.isNotEmpty ? widget.missing : context.appRead.shoppingList;

  Recipe? get _dish => _anyRestaurant ? null : widget.dish;

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    final res = await context.appRead.location.current();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _locStatus = res.status;
      if (res.area != null) _area = res.area;
    });
    if (_area != null) await _search();
  }

  Future<PlaceResult> _find(PlaceKind kind, SearchArea area, {bool refresh = false}) {
    final finder = context.appRead.placeFinder;
    return kind == PlaceKind.shop
        ? finder.findShops(area, missing: _missing, refresh: refresh)
        : finder.findRestaurants(area, dish: _dish, refresh: refresh);
  }

  Future<void> _search({bool refresh = false}) async {
    final area = _area;
    if (area == null) return;
    final kind = _kind;
    setState(() {
      _loading = true;
      _error = null;
    });
    // Start the other tab's search too, so switching is instant. The finder
    // shares in-flight requests and caches results.
    final other = kind == PlaceKind.shop ? PlaceKind.restaurant : PlaceKind.shop;
    if (!_results.containsKey(other) || refresh) {
      _find(other, area, refresh: refresh).then((r) {
        if (mounted && _area == area) setState(() => _results[other] = r);
      }, onError: (Object _) {});
    }
    try {
      final r = await _find(kind, area, refresh: refresh);
      if (!mounted || _area != area) return;
      setState(() => _results[kind] = r);
    } on GenieException catch (e) {
      if (mounted && _kind == kind) setState(() => _error = e);
    } finally {
      if (mounted && _kind == kind) setState(() => _loading = false);
    }
  }

  void _useTypedArea() {
    final t = _areaC.text.trim();
    if (t.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _area = SearchArea.named(t);
      _results.clear();
    });
    _search();
  }

  void _switchKind(PlaceKind k) {
    if (k == _kind) return;
    setState(() {
      _kind = k;
      _error = null;
      _loading = false;
    });
    if (!_results.containsKey(k) && _area != null) _search();
  }

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showToast(context, 'Couldn\'t open maps', icon: CupertinoIcons.exclamationmark_triangle_fill);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final result = _results[_kind];
    final bottom = widget.standalone ? MediaQuery.paddingOf(context).bottom + 24 : Insets.tabBarClearance + 10;

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Nearby'),
            previousPageTitle: widget.standalone ? 'Recipe' : null,
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
            trailing: _area != null
                ? CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _locating ? null : _locate,
                    child: Icon(CupertinoIcons.location_fill, color: Brand.orange, size: 22),
                  )
                : null,
          ),
          if (_area != null) CupertinoSliverRefreshControl(onRefresh: () => _search(refresh: true)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, 0),
            sliver: SliverList.list(children: [
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<PlaceKind>(
                  groupValue: _kind,
                  onValueChanged: (v) => v == null ? null : _switchKind(v),
                  children: const {
                    PlaceKind.shop: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Shops')),
                    PlaceKind.restaurant: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Eat out')),
                  },
                ),
              ),
              const SizedBox(height: 14),
              if (_kind == PlaceKind.shop) _shoppingCard(app, p),
              if (_kind == PlaceKind.restaurant && widget.dish != null) _dishCard(p),
              if (_area != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 4),
                  child: Row(children: [
                    Icon(_area!.hasCoords ? CupertinoIcons.location_solid : CupertinoIcons.map_pin_ellipse,
                        size: 14, color: p.secondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Near ${_area!.label}', style: T.footnote.copyWith(color: p.secondary)),
                    ),
                  ]),
                ),
            ]),
          ),
          ..._body(p, result),
          SliverToBoxAdapter(child: SizedBox(height: bottom)),
        ],
      ),
    );
  }

  List<Widget> _body(Palette p, PlaceResult? result) {
    Widget pad(Widget child) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.page),
          sliver: SliverToBoxAdapter(child: child),
        );

    if (_locating && _area == null) {
      return [pad(_status(p, const CupertinoActivityIndicator(radius: 14), 'Finding where you are…', null))];
    }
    if (_area == null) return [pad(_locationNeeded(p))];
    if (_loading && result == null) {
      return [
        pad(_status(
          p,
          const GenieOrb(size: 80, active: true),
          _kind == PlaceKind.shop ? 'Checking shops on Google Maps…' : 'Looking for places to eat…',
          'This takes a few seconds',
        )),
      ];
    }
    if (_error != null && result == null) {
      return [
        pad(EmptyState(
          icon: CupertinoIcons.wifi_exclamationmark,
          title: _error!.title,
          message: _error!.message,
          action: 'Try again',
          onAction: _search,
        )),
      ];
    }
    if (result == null) return const [];
    if (result.places.isEmpty) {
      return [
        pad(EmptyState(
          icon: CupertinoIcons.map,
          title: 'Nothing found nearby',
          message: result.summary ?? 'Try a different area or pull down to search again.',
          action: 'Search again',
          onAction: _search,
        )),
        if (result.sources.isNotEmpty) pad(_sources(p, result.sources)),
      ];
    }
    return [
      if (_loading)
        const SliverToBoxAdapter(
          child: Padding(padding: EdgeInsets.only(bottom: 8), child: CupertinoActivityIndicator()),
        ),
      if (result.summary != null && result.summary!.trim().isNotEmpty)
        pad(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(result.summary!, style: T.subhead.copyWith(color: p.secondary)),
        )),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.page),
        sliver: SliverList.separated(
          itemCount: result.places.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _PlaceCard(
            place: result.places[i],
            wanted: _kind == PlaceKind.shop ? _missing.map((m) => m.ingredient.name).toList() : const [],
            dishTitle: _dish?.title,
            onDirections: () => _open(context.appRead.placeFinder.directionsUri(result.places[i])),
            onMaps: result.places[i].mapsUri == null ? null : () => _open(Uri.parse(result.places[i].mapsUri!)),
          ),
        ),
      ),
      pad(Padding(
        padding: const EdgeInsets.only(top: 18),
        child: _sources(p, result.sources),
      )),
    ];
  }

  Widget _status(Palette p, Widget leading, String title, String? sub) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(children: [
          leading,
          const SizedBox(height: 18),
          Text(title, style: T.headline, textAlign: TextAlign.center),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub, style: T.footnote.copyWith(color: p.secondary)),
          ],
        ]),
      );

  Widget _locationNeeded(Palette p) {
    final forever = _locStatus == LocationStatus.deniedForever;
    final off = _locStatus == LocationStatus.serviceOff;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: SurfaceCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(CupertinoIcons.location_slash_fill, color: p.orange, size: 28),
            const SizedBox(height: 10),
            Text(off ? 'Location services are off' : 'Where are you?', style: T.title3),
            const SizedBox(height: 6),
            Text(
              'Recipe Genie only uses your location while this screen is open. You can also type a postcode or area instead.',
              style: T.subhead.copyWith(color: p.secondary),
            ),
            const SizedBox(height: 16),
            CupertinoTextField(
              controller: _areaC,
              placeholder: 'Postcode or area, e.g. E16 2RD',
              prefix: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Icon(CupertinoIcons.search, size: 18, color: p.tertiary),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(color: p.cardHigh, borderRadius: BorderRadius.circular(12)),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _useTypedArea(),
            ),
            const SizedBox(height: 12),
            GenieButton(label: 'Search this area', icon: CupertinoIcons.search, height: 50, onTap: _useTypedArea),
            const SizedBox(height: 8),
            SoftButton(
              label: forever || off ? 'Open Settings' : 'Use my location',
              icon: CupertinoIcons.location,
              onTap: forever || off ? () => context.appRead.location.openSettings() : _locate,
            ),
          ],
        ),
      ),
    );
  }

  Widget _shoppingCard(AppState app, Palette p) {
    final items = _missing;
    if (items.isEmpty) {
      return Row(children: [
        Icon(CupertinoIcons.cart, size: 16, color: p.secondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Tip: on a recipe, tap the ingredients you have and Genie will find the rest here.',
            style: T.footnote.copyWith(color: p.secondary),
          ),
        ),
      ]);
    }
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(CupertinoIcons.cart_fill, size: 18, color: Brand.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                app.shoppingFor != null ? 'For ${app.shoppingFor}' : 'Shopping list',
                style: T.subheadBold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.missing.isEmpty)
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(28, 28),
                onPressed: () {
                  app.clearShoppingList();
                  setState(() => _results.remove(PlaceKind.shop));
                  _search();
                },
                child: Text('Clear', style: T.footnote.copyWith(color: Brand.orange)),
              ),
          ]),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final i in items) Pill(label: i.ingredient.name, dense: true)],
          ),
        ],
      ),
    );
  }

  Widget _dishCard(Palette p) {
    final d = widget.dish!;
    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 48, height: 48, child: RecipeImage(recipe: d, emojiSize: 24)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_anyRestaurant ? 'Any restaurant' : 'Places serving', style: T.caption.copyWith(color: p.secondary)),
              Text(d.title, style: T.subheadBold, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        CupertinoSwitch(
          value: !_anyRestaurant,
          activeTrackColor: Brand.orange,
          onChanged: (v) {
            setState(() {
              _anyRestaurant = !v;
              _results.remove(PlaceKind.restaurant);
            });
            _search();
          },
        ),
      ]),
    );
  }

  Widget _sources(Palette p, List<MapsSource> sources) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(CupertinoIcons.map_fill, size: 14, color: p.secondary),
          const SizedBox(width: 6),
          Text('Sources · Google Maps', style: T.footnoteBold.copyWith(color: p.secondary)),
        ]),
        const SizedBox(height: 6),
        for (final s in sources.take(12))
          CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 4),
            minimumSize: Size.zero,
            alignment: Alignment.centerLeft,
            onPressed: () => _open(Uri.parse(s.uri)),
            child: Text(s.title, style: T.footnote.copyWith(color: p.blue), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        const SizedBox(height: 10),
        Text(
          'Opening hours, distances and stock are estimates from Google Maps data. Check with the place before you go.',
          style: T.caption.copyWith(color: p.tertiary),
        ),
      ],
    );
  }
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.wanted,
    required this.dishTitle,
    required this.onDirections,
    required this.onMaps,
  });

  final Place place;
  final List<String> wanted;
  final String? dishTitle;
  final VoidCallback onDirections;
  final VoidCallback? onMaps;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final pl = place;
    final meta = <String>[
      if (pl.distanceKm != null) '${pl.distanceKm!.toStringAsFixed(pl.distanceKm! < 10 ? 1 : 0)} km',
      if (pl.walkMinutes != null && pl.distanceKm! <= 3) '${pl.walkMinutes} min walk',
      if (pl.cuisine != null && pl.cuisine!.isNotEmpty) pl.cuisine!,
      if (pl.priceLevel != null && pl.priceLevel! > 0) '£' * pl.priceLevel!.clamp(1, 4),
    ];
    final stocked = {for (final s in pl.stocks) s.toLowerCase()};

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: pl.kind == PlaceKind.shop ? Brand.warm : Brand.genie,
                ),
                child: Icon(
                  pl.kind == PlaceKind.shop ? CupertinoIcons.cart_fill : CupertinoIcons.house_alt_fill,
                  color: CupertinoColors.white,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pl.name, style: T.headline),
                    if (meta.isNotEmpty)
                      Text(meta.join(' · '), style: T.footnote.copyWith(color: p.secondary)),
                    if (pl.address.isNotEmpty)
                      Text(pl.address, style: T.footnote.copyWith(color: p.tertiary), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (pl.rating != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(children: [
                    Icon(CupertinoIcons.star_fill, size: 13, color: p.yellow),
                    const SizedBox(width: 3),
                    Text(pl.rating!.toStringAsFixed(1), style: T.subheadBold),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (pl.openNow != null)
                Pill(
                  label: pl.openNow! ? 'Open now' : 'Closed',
                  dense: true,
                  color: pl.openNow! ? p.green : p.red,
                ),
              if (pl.openingHours != null && pl.openingHours!.isNotEmpty)
                Pill(label: pl.openingHours!, icon: CupertinoIcons.clock, dense: true),
              if (dishTitle != null && pl.servesDish)
                Pill(label: 'Serves it', icon: CupertinoIcons.checkmark_alt, dense: true, color: Brand.orange),
            ],
          ),
          if (wanted.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final w in wanted)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                      stocked.any((s) => s.contains(w.toLowerCase()) || w.toLowerCase().contains(s))
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.question_circle,
                      size: 14,
                      color: stocked.any((s) => s.contains(w.toLowerCase()) || w.toLowerCase().contains(s)) ? p.green : p.tertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(w, style: T.footnote.copyWith(color: p.secondary)),
                  ]),
              ],
            ),
          ],
          if (pl.note != null && pl.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(pl.note!, style: T.footnote.copyWith(color: p.secondary)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: GenieButton(
                label: 'Directions',
                icon: CupertinoIcons.arrow_turn_up_right,
                height: 44,
                onTap: onDirections,
              ),
            ),
            if (onMaps != null) ...[
              const SizedBox(width: 10),
              Pressable(
                onTap: onMaps,
                semanticLabel: 'View on Google Maps',
                child: Glass(
                  radius: 22,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(CupertinoIcons.map, size: 16, color: p.label),
                    const SizedBox(width: 6),
                    Text('Google Maps', style: T.footnoteBold),
                  ]),
                ),
              ),
            ],
          ]),
        ],
      ),
    );
  }
}
