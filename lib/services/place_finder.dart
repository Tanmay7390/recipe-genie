// PlaceFinder service (F6): real nearby shops and restaurants from Gemini
// grounded on Google Maps. Every result keeps its Google Maps source link,
// which the UI shows with the result as Google's terms require.

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/models.dart';
import 'genie_config.dart';
import 'genie_service.dart' show GenieException;

/// Where to search: device coordinates, or an area the user typed when
/// location is refused (the app must still work — §2.5).
class SearchArea {
  const SearchArea.coords(double this.lat, double this.lng) : text = null;
  const SearchArea.named(String this.text)
      : lat = null,
        lng = null;

  final double? lat;
  final double? lng;
  final String? text;

  bool get hasCoords => lat != null && lng != null;
  String get label => text ?? 'your current location';
}

enum LocationStatus { granted, denied, deniedForever, serviceOff }

class LocationResult {
  const LocationResult(this.status, [this.area]);
  final LocationStatus status;
  final SearchArea? area;
}

/// Location is read once, only while the Nearby screen is open (BR5).
class LocationService {
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult(LocationStatus.serviceOff);
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return const LocationResult(LocationStatus.deniedForever);
      if (perm == LocationPermission.denied) return const LocationResult(LocationStatus.denied);
      // A fix from the last few minutes is good enough for "nearby" and is instant.
      final last = await Geolocator.getLastKnownPosition().catchError((_) => null);
      if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 5)) {
        return LocationResult(LocationStatus.granted, SearchArea.coords(last.latitude, last.longitude));
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 8)),
      );
      return LocationResult(LocationStatus.granted, SearchArea.coords(pos.latitude, pos.longitude));
    } catch (e) {
      debugPrint('Location failed: $e');
      final last = await Geolocator.getLastKnownPosition().catchError((_) => null);
      if (last != null) return LocationResult(LocationStatus.granted, SearchArea.coords(last.latitude, last.longitude));
      return const LocationResult(LocationStatus.denied);
    }
  }

  Future<void> openSettings() => Geolocator.openAppSettings();
}

class MapsSource {
  const MapsSource(this.title, this.uri);
  final String title;
  final String uri;
}

class PlaceResult {
  const PlaceResult(this.places, this.sources, this.summary);
  final List<Place> places;
  final List<MapsSource> sources;
  final String? summary;
}

class PlaceFinder {
  PlaceFinder(this.config);
  final GenieConfig config;

  /// Results are cached for a while so switching tabs or coming back is instant.
  static const _cacheFor = Duration(minutes: 10);
  final _cache = <String, (DateTime, PlaceResult)>{};
  final _inFlight = <String, Future<PlaceResult>>{};

  GenerativeModel _model(SearchArea area, ThinkingConfig? thinking) =>
      FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true).generativeModel(
        model: config.placesModel,
        tools: [Tool.googleMaps()],
        toolConfig: area.hasCoords
            ? ToolConfig(
                retrievalConfig: RetrievalConfig(
                  latLng: LatLng(latitude: area.lat!, longitude: area.lng!),
                  languageCode: 'en-GB',
                ),
              )
            : null,
        systemInstruction: Content.system(
          'You find real places with the Google Maps tool. Always call Google Maps first and use only places it '
          'returns, with their real distance, hours and rating. Never answer from memory.',
        ),
        generationConfig: GenerationConfig(temperature: 0.2, thinkingConfig: thinking),
      );

  static const _format = '''
Reply with only a JSON object, no markdown:
{"summary": string (one short sentence),
 "places": [{"name": string, "address": string, "distanceKm": number, "openingHours": string (today's hours),
   "openNow": boolean, "rating": number (Google rating), "priceLevel": integer 1-4, "cuisine": string,
   "stocks": [string], "servesDish": boolean, "note": string (max 12 words)}]}
Use only real places from Google Maps. Omit fields you don't know.''';

  String _where(SearchArea a) =>
      a.hasCoords ? 'near latitude ${a.lat!.toStringAsFixed(3)}, longitude ${a.lng!.toStringAsFixed(3)}' : 'in or near ${a.text}';

  /// Shops for missing ingredients (F6.2), closest open shops first.
  Future<PlaceResult> findShops(SearchArea area, {List<RecipeIngredient> missing = const [], bool refresh = false}) {
    final items = missing.map((m) => m.ingredient.name).toList();
    final prompt = '''
Find up to 6 grocery shops or supermarkets within walking distance ${_where(area)}${items.isEmpty ? '' : ' where the user can buy: ${items.join(', ')}'}.
Prefer shops that are open now and likely to stock everything. For each, list in "stocks" which of the requested items it is likely to sell.
$_format''';
    return _search(area, prompt, PlaceKind.shop, refresh: refresh);
  }

  /// Restaurants that serve the dish, or similar food (F6.3).
  Future<PlaceResult> findRestaurants(SearchArea area, {Recipe? dish, bool refresh = false}) {
    final prompt = dish == null
        ? 'Find up to 8 well-rated restaurants ${_where(area)}.\n$_format'
        : '''
Find up to 8 restaurants ${_where(area)} that serve "${dish.title}" (${dish.cuisine}) or a very similar dish.
Set servesDish true only if the dish is likely on their menu. Rank by how well they match, then rating.
$_format''';
    return _search(area, prompt, PlaceKind.restaurant, refresh: refresh);
  }

  Future<PlaceResult> _search(SearchArea area, String prompt, PlaceKind kind, {bool refresh = false}) {
    final key = '${kind.name}|$prompt';
    final hit = _cache[key];
    if (!refresh && hit != null && DateTime.now().difference(hit.$1) < _cacheFor) return Future.value(hit.$2);
    // Block body on purpose: `whenComplete` waits for a returned future, and
    // `remove` would return this very future, so an arrow body deadlocks.
    return _inFlight[key] ??= _fetch(area, prompt, kind).then((r) {
      _cache[key] = (DateTime.now(), r);
      return r;
    }).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  /// Forgets cached results, e.g. on pull to refresh.
  void clearCache() => _cache.clear();

  Future<PlaceResult> _fetch(SearchArea area, String prompt, PlaceKind kind) async {
    try {
      var res = await _model(area, config.placesThinking)
          .generateContent([Content.text(prompt)])
          .timeout(const Duration(seconds: 40));
      // Accuracy first: if the first pass didn't use Google Maps, ask again
      // with the model's default thinking rather than show places from its
      // memory. At "medium" this retry is rare (0 of 6 measured searches).
      _logUsage('first', res);
      if (config.placesThinking != null && _mapsChunks(res).isEmpty) {
        debugPrint('Places: no Maps grounding, retrying with default thinking');
        res = await _model(area, null).generateContent([Content.text(prompt)]).timeout(const Duration(seconds: 45));
        _logUsage('retry', res);
      }
      final chunks = _mapsChunks(res);
      final sources = [
        for (final c in chunks)
          if (c.maps?.uri != null) MapsSource(c.maps!.title ?? 'Google Maps', c.maps!.uri!),
      ];
      final placeIds = {
        for (final c in chunks)
          if (c.maps?.title != null) _norm(c.maps!.title!): (c.maps!.uri, c.maps!.placeId),
      };

      final json = _decode(res.text);
      final places = <Place>[];
      for (final raw in (json['places'] as List? ?? const [])) {
        final p = Map<String, dynamic>.from(raw as Map);
        final name = (p['name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;
        final match = placeIds[_norm(name)] ??
            placeIds.entries.where((e) => e.key.contains(_norm(name)) || _norm(name).contains(e.key)).firstOrNull?.value;
        places.add(Place(
          name: name,
          kind: kind,
          address: (p['address'] as String?)?.trim() ?? '',
          distanceKm: (p['distanceKm'] as num?)?.toDouble(),
          openingHours: p['openingHours'] as String?,
          openNow: p['openNow'] as bool?,
          rating: (p['rating'] as num?)?.toDouble(),
          priceLevel: (p['priceLevel'] as num?)?.toInt(),
          cuisine: p['cuisine'] as String?,
          stocks: List<String>.from(p['stocks'] as List? ?? const []),
          servesDish: p['servesDish'] == true,
          note: p['note'] as String?,
          mapsUri: match?.$1,
          placeId: match?.$2,
        ));
      }
      places.sort((a, b) {
        if (kind == PlaceKind.restaurant && a.servesDish != b.servesDish) return a.servesDish ? -1 : 1;
        if (kind == PlaceKind.shop && a.stocks.length != b.stocks.length) return b.stocks.length.compareTo(a.stocks.length);
        return (a.distanceKm ?? 99).compareTo(b.distanceKm ?? 99);
      });
      return PlaceResult(places, sources, json['summary'] as String?);
    } on FirebaseAIException catch (e) {
      throw GenieException('Couldn\'t search nearby', e.message.length > 140 ? '${e.message.substring(0, 140)}…' : e.message);
    } on FormatException {
      throw const GenieException('Couldn\'t read the results', 'Google Maps returned something unexpected. Pull to refresh.');
    } catch (e) {
      if (e is GenieException) rethrow;
      throw const GenieException('Couldn\'t search nearby', 'Check your connection and try again.');
    }
  }

  static void _logUsage(String pass, GenerateContentResponse res) {
    if (!kDebugMode) return;
    final u = res.usageMetadata;
    debugPrint('Places usage ($pass): in=${u?.promptTokenCount} out=${u?.candidatesTokenCount} '
        'think=${u?.thoughtsTokenCount} tool=${u?.toolUsePromptTokenCount} grounded=${_mapsChunks(res).length}');
  }

  static List<GroundingChunk> _mapsChunks(GenerateContentResponse res) => [
        for (final c in res.candidates.firstOrNull?.groundingMetadata?.groundingChunks ?? const <GroundingChunk>[])
          if (c.maps?.uri != null) c,
      ];

  /// Walking directions to a chosen place (F6.4) in the platform's maps app.
  Uri directionsUri(Place p) {
    final dest = [p.name, p.address].where((s) => s.isNotEmpty).join(', ');
    if (Platform.isIOS) {
      return Uri.https('maps.apple.com', '/', {'daddr': dest, 'dirflg': 'w'});
    }
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': dest,
      if (p.placeId != null) 'destination_place_id': p.placeId!.replaceFirst('places/', ''),
      'travelmode': 'walking',
    });
  }

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static Map<String, dynamic> _decode(String? raw) {
    if (raw == null) throw const FormatException('empty');
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) throw const FormatException('no json');
    return Map<String, dynamic>.from(jsonDecode(raw.substring(start, end + 1)) as Map);
  }
}
