// RecipeGenerator service (F2, F3, F5.4) on Firebase AI Logic (Gemini).
//
// Requests go through Firebase with App Check, so no AI API key ships in
// the app (NF3). Model names come from Remote Config (see GenieConfig).

import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'genie_config.dart';
import 'link_parser.dart';

typedef ProgressCallback = void Function(int stage);

class GenieException implements Exception {
  const GenieException(this.title, this.message, {this.canRetry = true});
  final String title;
  final String message;
  final bool canRetry;

  @override
  String toString() => '$title: $message';
}

class MoodResult {
  const MoodResult({required this.ideas, required this.understood, this.maxMinutes});
  final List<MoodIdea> ideas;
  final List<String> understood;
  final int? maxMinutes;
}

class GenieService {
  GenieService(this.config, {LinkResolver? resolver}) : resolver = resolver ?? LinkResolver();

  final GenieConfig config;
  final LinkResolver resolver;

  FirebaseAI get _ai => FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true);

  List<String> stagesFor(SourceKind kind) => switch (kind) {
        SourceKind.video => const [
            'Opening the video',
            'Watching and listening',
            'Writing ingredients & steps',
            'Checking your allergies',
          ],
        SourceKind.photo => const [
            'Looking at your dish',
            'Spotting the ingredients',
            'Writing Genie\'s version',
            'Checking your allergies',
          ],
        SourceKind.mood => const [
            'Understanding your craving',
            'Matching your diet & time',
            'Picking three dishes',
          ],
      };

  // ───────────────────────────── Schemas ─────────────────────────────

  static final _allergenEnum = Schema.enumString(
    enumValues: Allergen.values.map((a) => a.name).toList(),
    description: 'UK major allergen. "milk" means any dairy; "gluten" means cereals containing gluten '
        '(wheat, rye, barley, oats); "treeNuts" excludes peanuts and coconut.',
  );

  static final _dietEnum = Schema.enumString(
    enumValues: DietType.values.where((d) => d != DietType.none).map((d) => d.name).toList(),
    description: '"keto" means low carb (under ~20 g net carbs per serving).',
  );

  static final _recipeSchema = Schema.object(
    properties: {
      'found': Schema.boolean(
        description: 'False only if no recipe can be produced from the input; then use empty strings, 0 and '
            'empty arrays for the other fields. When true, ingredients and steps must be complete.',
      ),
      'reason': Schema.string(description: 'If found is false, a short, friendly reason for the user.'),
      'title': Schema.string(description: 'Dish name, Title Case, max 6 words.'),
      'subtitle': Schema.string(description: 'One appetising line, max 14 words.'),
      'emoji': Schema.string(description: 'One food emoji for the dish.'),
      'servings': Schema.integer(minimum: 1, maximum: 12),
      'totalMinutes': Schema.integer(minimum: 1, maximum: 600),
      'difficulty': Schema.enumString(enumValues: Difficulty.values.map((d) => d.name).toList()),
      'cuisine': Schema.string(description: 'One word, e.g. Italian, Thai, Indian, Mexican, Modern.'),
      'costPerServingGbp': Schema.number(description: 'Estimated UK supermarket cost per serving in GBP.'),
      'nutrition': Schema.object(
        description: 'Estimated per serving.',
        properties: {
          'calories': Schema.integer(),
          'protein': Schema.integer(description: 'grams'),
          'carbs': Schema.integer(description: 'grams'),
          'fat': Schema.integer(description: 'grams'),
        },
      ),
      'diets': Schema.array(items: _dietEnum, description: 'Every diet the dish fully satisfies as written.'),
      'tags': Schema.array(items: Schema.string(), description: 'Lowercase tags, e.g. spicy, quick, comfort, breakfast.'),
      'tools': Schema.array(items: Schema.string(), description: 'Equipment needed.'),
      'ingredients': Schema.array(
        items: Schema.object(
          properties: {
            'name': Schema.string(description: 'Plain ingredient name, e.g. "Double cream".'),
            'quantity': Schema.number(description: 'Amount for the stated servings; 0 if "to taste".'),
            'unit': Schema.string(description: 'Metric: g, kg, ml, l, tsp, tbsp, or a count word like "cloves". Empty for whole items.'),
            'note': Schema.string(description: 'Preparation, e.g. "finely chopped".'),
            'category': Schema.enumString(enumValues: ingredientCategories),
            'allergens': Schema.array(items: _allergenEnum),
            'safeSwaps': Schema.array(
              description: 'Only for ingredients containing one of the user\'s allergens: up to 2 replacements '
                  'that contain none of the user\'s allergens.',
              items: Schema.object(properties: {
                'name': Schema.string(),
                'why': Schema.string(description: 'Max 8 words.'),
                'allergens': Schema.array(items: _allergenEnum),
              }, optionalProperties: ['allergens']),
            ),
          },
          optionalProperties: ['note', 'safeSwaps'],
          propertyOrdering: ['name', 'quantity', 'unit', 'note', 'category', 'allergens', 'safeSwaps'],
        ),
      ),
      'steps': Schema.array(
        items: Schema.object(
          properties: {
            'instruction': Schema.string(description: 'One clear action, max 35 words, second person.'),
            'durationSec': Schema.integer(description: 'Active time for a timer; 0 if no timer is needed.'),
            'kind': Schema.enumString(enumValues: StepKind.values.map((k) => k.name).toList()),
            'tip': Schema.string(description: 'Optional short helpful tip for a beginner.'),
            'videoTimestampSec': Schema.integer(description: 'Second in the video where this step is shown, if known.'),
          },
          optionalProperties: ['tip', 'videoTimestampSec'],
          propertyOrdering: ['instruction', 'durationSec', 'kind', 'tip', 'videoTimestampSec'],
        ),
      ),
    },
    // Everything except `reason` is required: with optional fields some
    // models return only {found, title} and skip the recipe itself.
    optionalProperties: ['reason'],
    propertyOrdering: [
      'found', 'reason', 'title', 'subtitle', 'emoji', 'servings', 'totalMinutes', 'difficulty', 'cuisine',
      'costPerServingGbp', 'nutrition', 'diets', 'tags', 'tools', 'ingredients', 'steps',
    ],
  );

  static final _moodSchema = Schema.object(
    properties: {
      'understood': Schema.array(
        items: Schema.string(),
        description: '2–4 very short chips describing how you read the request, e.g. "Spicy", "≤ 20 min", "Vegetarian".',
      ),
      'maxMinutes': Schema.integer(description: 'Time limit the user asked for, if any.'),
      'ideas': Schema.array(
        minItems: 3,
        maxItems: 3,
        items: Schema.object(properties: {
          'title': Schema.string(),
          'description': Schema.string(description: 'Max 16 words.'),
          'emoji': Schema.string(),
          'minutes': Schema.integer(),
          'calories': Schema.integer(description: 'Estimated per serving.'),
          'cuisine': Schema.string(),
          'why': Schema.string(description: 'Why it fits the mood, max 10 words.'),
          'diets': Schema.array(items: _dietEnum),
          'mainIngredients': Schema.array(items: Schema.string(), maxItems: 5),
        }),
      ),
    },
    optionalProperties: ['maxMinutes'],
  );

  static const _system = '''
You are Genie, the cooking assistant inside the Recipe Genie app. You turn videos, photos and cravings into safe,
beginner-friendly recipes. Rules:
- Use UK English, metric units and ingredients from UK supermarkets.
- Steps are short, ordered, one action each, with realistic timer durations.
- Declare allergens for every ingredient accurately (UK 14 major allergens). When unsure, include the allergen.
- Respect the user's diet type. Never claim a dish is allergen-free.
- Nutrition and cost are estimates.
- Return only JSON that matches the schema.''';

  GenerativeModel _jsonModel(Schema schema,
          {String? model, ThinkingConfig? thinking, List<Tool>? tools, double temperature = 0.4}) =>
      _ai.generativeModel(
        model: model ?? config.model,
        systemInstruction: Content.system(_system),
        tools: tools,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: schema,
          temperature: temperature,
          thinkingConfig: model == null ? config.thinking : thinking,
        ),
      );

  // ───────────────────────────── Video (F2) ─────────────────────────────

  Future<Recipe> fromVideo(VideoLink link, DietProfile profile, {ProgressCallback? onProgress}) async {
    onProgress?.call(0);
    final p = link.platform;
    // Gemini watches YouTube videos itself, so fetch the credit details in
    // parallel; TikTok/Instagram need the caption before asking.
    final metaFuture = resolver.resolve(link);
    var meta = p == SourcePlatform.youtube ? VideoMeta(link: link) : await metaFuture;
    onProgress?.call(1);

    final prompt = StringBuffer()
      ..writeln('Extract the exact recipe shown in this ${p.label} video. Keep the creator\'s ingredients, '
          'quantities and method — do not invent a different dish. Fill gaps (e.g. missing quantities) with '
          'sensible amounts. If the video does not show or describe a recipe, set found to false.')
      ..writeln()
      ..writeln('Video URL: ${link.canonical}');
    if (meta.creator != null) prompt.writeln('Creator: ${meta.creator}');
    if (meta.caption != null && meta.caption!.trim().isNotEmpty) {
      prompt.writeln('Caption / description:\n"""${meta.caption!.trim()}"""');
    }
    prompt
      ..writeln()
      ..writeln(_profileBrief(profile));

    final parts = <Part>[];
    List<Tool>? tools;
    if (p == SourcePlatform.youtube) {
      // Gemini watches public YouTube videos directly (audio + frames).
      parts.add(FileData('video/*', link.canonical));
      prompt.writeln('Include videoTimestampSec for each step where it appears in the video.');
    } else {
      if (meta.thumbnailBytes != null) parts.add(InlineDataPart('image/jpeg', meta.thumbnailBytes!));
      prompt.writeln('Use the caption, the cover frame and the page at the URL. If the caption names the dish but '
          'not the full method, search for this creator\'s recipe.');
      tools = [Tool.urlContext(), Tool.googleSearch()];
    }

    final content = [Content.multi([TextPart(prompt.toString()), ...parts])];
    final json = await _generate(
      content,
      tools: tools,
      onChars: (n) => onProgress?.call(n > 0 ? 2 : 1),
    );
    meta = await metaFuture;

    if (json['found'] != true || (json['ingredients'] as List?)?.isEmpty != false) {
      throw GenieException(
        'No recipe in this video',
        (json['reason'] as String?)?.trim().isNotEmpty == true
            ? json['reason'] as String
            : 'Genie couldn\'t find ingredients or cooking steps. Try a photo of the dish or describe it instead.',
        canRetry: false,
      );
    }
    onProgress?.call(3);
    return _toRecipe(
      json,
      id: 'v_${_hash(link.canonical)}',
      imageUrl: meta.thumbnailUrl,
      source: RecipeSource(
        kind: SourceKind.video,
        platform: p,
        url: link.canonical,
        creator: meta.creator ?? '${p.label} creator',
        caption: meta.caption,
        thumbnailUrl: meta.thumbnailUrl,
      ),
    );
  }

  // ───────────────────────────── Photo (F3.1) ─────────────────────────────

  Future<Recipe> fromPhoto(
    Uint8List bytes,
    String mimeType,
    DietProfile profile, {
    required String recipeId,
    ProgressCallback? onProgress,
  }) async {
    onProgress?.call(0);
    final prompt = '''
Identify the dish in this photo and write Genie's own home-cook version of it — an original recipe, not a copy of any
restaurant's. If the photo isn't food, set found to false and say so kindly.

${_profileBrief(profile)}''';
    var reported = 0;
    final json = await _generate(
      [Content.multi([TextPart(prompt), InlineDataPart(mimeType, bytes)])],
      onChars: (n) {
        final stage = n > 1200 ? 2 : 1;
        if (stage != reported) onProgress?.call(reported = stage);
      },
    );
    if (json['found'] != true) {
      throw GenieException(
        'Genie couldn\'t see a dish',
        (json['reason'] as String?) ?? 'Try another photo with the food in clear view.',
        canRetry: false,
      );
    }
    onProgress?.call(3);
    return _toRecipe(json, id: recipeId, source: const RecipeSource(kind: SourceKind.photo));
  }

  // ───────────────────────────── Mood (F3.2, F3.3) ─────────────────────────────

  static int? parseMaxMinutes(String text) {
    final t = text.toLowerCase();
    final m = RegExp(r'(\d{1,3})\s*-?\s*(?:min|mins|minute|minutes)\b').firstMatch(t);
    if (m != null) return int.parse(m.group(1)!);
    if (t.contains('half an hour') || t.contains('half hour')) return 30;
    if (RegExp(r'\b(an|one|1)\s*hour\b').hasMatch(t)) return 60;
    return null;
  }

  Future<MoodResult> suggestByMood(String prompt, DietProfile profile, {ProgressCallback? onProgress}) async {
    onProgress?.call(0);
    final limit = parseMaxMinutes(prompt);
    final model = _jsonModel(_moodSchema, model: config.fastModel, thinking: config.fastThinking, temperature: 0.9);
    final request = '''
The user said: "$prompt"
Suggest exactly three different dishes that fit this mood.
${limit != null ? 'Each dish must take $limit minutes or less in total.' : 'If no time is given, prefer dishes within ${profile.routine.weekdayMinutes} minutes.'}
${_profileBrief(profile)}
Avoid dishes whose main ingredients contain the user's allergens.''';

    onProgress?.call(1);
    final json = await _run(() async {
      final res = await model.generateContent([Content.text(request)]);
      if (kDebugMode) {
        final u = res.usageMetadata;
        debugPrint('Genie usage (mood): in=${u?.promptTokenCount} out=${u?.candidatesTokenCount} '
            'think=${u?.thoughtsTokenCount}');
      }
      return _decode(res.text);
    });
    onProgress?.call(2);

    final maxMinutes = limit ?? (json['maxMinutes'] as num?)?.toInt();
    var ideas = [
      for (final i in (json['ideas'] as List? ?? const [])) MoodIdea.fromJson(Map<String, dynamic>.from(i as Map)),
    ];
    // BR4: enforce the diet type and time limit even if the model drifts.
    ideas = ideas
        .where((i) => profile.dietType == DietType.none || i.diets.contains(profile.dietType))
        .where((i) => maxMinutes == null || i.minutes <= maxMinutes)
        .take(3)
        .toList();
    if (ideas.isEmpty) {
      throw GenieException(
        'Nothing fits yet',
        maxMinutes != null
            ? 'Genie couldn\'t find a dish that fits your diet in $maxMinutes minutes. Try allowing a little more time.'
            : 'Try describing it another way — a cuisine, an ingredient or how you feel.',
      );
    }
    onProgress?.call(3);
    return MoodResult(
      ideas: ideas,
      understood: List<String>.from(json['understood'] as List? ?? const []),
      maxMinutes: maxMinutes,
    );
  }

  /// Writes the full recipe for a chosen mood idea.
  final _ideaPrefetch = <String, Future<Recipe>>{};

  String _ideaKey(MoodIdea idea, String prompt, DietProfile profile) =>
      _hash('${idea.title}|$prompt|${jsonEncode(profile.toJson())}');

  /// Starts writing the recipe for [idea] in the background (the top mood
  /// idea, while the user is still reading), so opening it is near-instant.
  void prefetchIdea(MoodIdea idea, String moodPrompt, DietProfile profile, {InputMode mode = InputMode.chat}) {
    if (_ideaPrefetch.length >= 4) _ideaPrefetch.remove(_ideaPrefetch.keys.first);
    final key = _ideaKey(idea, moodPrompt, profile);
    if (_ideaPrefetch.containsKey(key)) return;
    final f = _writeIdea(idea, moodPrompt, profile, mode: mode);
    _ideaPrefetch[key] = f;
    // A failed prefetch is dropped quietly; tapping the idea retries it.
    f.then((_) {}, onError: (Object _) {
      _ideaPrefetch.remove(key);
    });
  }

  Future<Recipe> recipeForIdea(MoodIdea idea, String moodPrompt, DietProfile profile,
      {InputMode mode = InputMode.chat, ProgressCallback? onProgress}) async {
    final pending = _ideaPrefetch.remove(_ideaKey(idea, moodPrompt, profile));
    if (pending != null) {
      onProgress?.call(1);
      try {
        return await pending;
      } catch (_) {
        // Fall through and try again in the foreground.
      }
    }
    return _writeIdea(idea, moodPrompt, profile, mode: mode, onProgress: onProgress);
  }

  Future<Recipe> _writeIdea(MoodIdea idea, String moodPrompt, DietProfile profile,
      {InputMode mode = InputMode.chat, ProgressCallback? onProgress}) async {
    onProgress?.call(0);
    final request = '''
Write the full recipe for "${idea.title}" (${idea.cuisine}) — ${idea.description}.
It was suggested for the craving: "$moodPrompt". It must take ${idea.minutes} minutes or less.
Main ingredients: ${idea.mainIngredients.join(', ')}.

${_profileBrief(profile)}''';
    final json = await _generate([Content.text(request)], onChars: (n) => onProgress?.call(n > 0 ? 1 : 0));
    onProgress?.call(2);
    return _toRecipe(
      json,
      id: 'm_${_hash('${idea.title}|$moodPrompt|${DateTime.now().millisecondsSinceEpoch}')}',
      source: RecipeSource(kind: SourceKind.mood, prompt: moodPrompt, inputMode: mode),
    );
  }

  // ───────────────────────────── Cooking help (F5.4) ─────────────────────────────

  CookingChat startCookingChat(Recipe recipe, DietProfile profile) {
    final model = _ai.generativeModel(
      model: config.fastModel,
      generationConfig: GenerationConfig(temperature: 0.5, maxOutputTokens: 400, thinkingConfig: config.fastThinking),
      systemInstruction: Content.system('''
You are Genie, a calm, friendly cooking coach helping someone cook "${recipe.title}" right now in their kitchen.
Answer in 1–3 short sentences of plain spoken English (it may be read aloud): no markdown, lists or emoji.
Give practical fixes for taste, texture, timing and substitutions. Food safety first: poultry 75°C, reheat until
piping hot. ${_profileBrief(profile)} Never suggest an ingredient containing the user's allergens.

Recipe (${recipe.servings} servings):
Ingredients: ${recipe.ingredients.map((i) => '${i.amountLabel} ${i.ingredient.name}').join('; ')}
Steps:
${[for (var i = 0; i < recipe.steps.length; i++) '${i + 1}. ${recipe.steps[i].instruction}'].join('\n')}'''),
    );
    return CookingChat._(model.startChat(), this);
  }

  // ───────────────────────────── Dish image (optional) ─────────────────────────────

  /// Generates a hero photo for recipes without one. Off unless Remote
  /// Config sets `genie_image_model` (image models need the Blaze plan).
  Future<Uint8List?> dishImage(Recipe r) async {
    if (!config.imagesEnabled) return null;
    try {
      final model = _ai.generativeModel(
        model: config.imageModel,
        generationConfig: GenerationConfig(responseModalities: [ResponseModalities.text, ResponseModalities.image]),
      );
      final res = await model.generateContent([
        Content.text('A realistic, appetising overhead food photograph of ${r.title}: ${r.subtitle}. '
            'Home-cooked, natural window light, ceramic plate on a wooden table, no text, no people.'),
      ]);
      return res.inlineDataParts.firstOrNull?.bytes;
    } catch (e) {
      debugPrint('Dish image failed: $e');
      return null;
    }
  }

  // ───────────────────────────── Helpers ─────────────────────────────

  String _profileBrief(DietProfile p) {
    final b = StringBuffer('User profile — ');
    b.write(p.dietType == DietType.none ? 'Diet: no preference. ' : 'Diet: ${p.dietType.name} (${p.dietType.label}). ');
    if (p.allergies.isEmpty) {
      b.write('Allergies: none saved. ');
    } else {
      b.write('Allergies: ${p.allergies.map((a) => '${a.allergen.name} (${a.severity.label.toLowerCase()})').join(', ')}. ');
    }
    b.write('Daily calorie goal: ${p.dailyCalorieGoal} kcal. Goal: ${p.routine.goal.label}. '
        'Usual weekday cooking time: ${p.routine.weekdayMinutes} min.');
    return b.toString();
  }

  /// Streams a structured response so the UI can show real progress.
  /// If a model rejects tools combined with a JSON schema, retries without tools.
  Future<Map<String, dynamic>> _generate(List<Content> content,
      {List<Tool>? tools, void Function(int chars)? onChars}) async {
    Future<Map<String, dynamic>> attempt(List<Tool>? t) async {
      final buf = StringBuffer();
      UsageMetadata? usage;
      await for (final chunk in _jsonModel(_recipeSchema, tools: t).generateContentStream(content)) {
        usage = chunk.usageMetadata ?? usage;
        final text = chunk.text;
        if (text != null && text.isNotEmpty) {
          buf.write(text);
          onChars?.call(buf.length);
        }
      }
      final raw = buf.toString();
      try {
        final json = _decode(raw);
        if (kDebugMode) {
          debugPrint('Genie JSON (${t == null ? 'no tools' : 'tools'}): found=${json['found']} '
              'ingredients=${(json['ingredients'] as List?)?.length} steps=${(json['steps'] as List?)?.length} '
              'reason=${json['reason']} keys=${json.keys.toList()}');
          debugPrint('Genie usage: in=${usage?.promptTokenCount} out=${usage?.candidatesTokenCount} '
              'think=${usage?.thoughtsTokenCount} tool=${usage?.toolUsePromptTokenCount}');
        }
        return json;
      } on FormatException {
        if (kDebugMode) debugPrint('Genie raw (${raw.length} chars): ${raw.length > 600 ? '${raw.substring(0, 300)} … ${raw.substring(raw.length - 300)}' : raw}');
        rethrow;
      }
    }

    if (tools == null) return _run(() => attempt(null));
    try {
      return await attempt(tools).timeout(const Duration(seconds: 75));
    } on GenieException {
      rethrow;
    } catch (e) {
      debugPrint('Retrying without tools: $e');
      return _run(() => attempt(null));
    }
  }

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 90));
    } on GenieException {
      rethrow;
    } on TimeoutException {
      throw const GenieException('Genie is taking too long', 'The AI service didn\'t answer in time. Please try again.');
    } on SocketException {
      throw const GenieException('You\'re offline', 'Connect to the internet and try again.');
    } on QuotaExceeded {
      throw const GenieException('Genie is very busy', 'Too many requests right now. Please try again in a minute.');
    } on ServiceApiNotEnabled {
      throw const GenieException(
        'AI isn\'t switched on',
        'Enable Firebase AI Logic (Gemini Developer API) for this Firebase project, then try again.',
        canRetry: false,
      );
    } on UnsupportedUserLocation {
      throw const GenieException('Not available here', 'The AI service isn\'t available in your region yet.', canRetry: false);
    } on FirebaseAIException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('billing') || m.contains('credits') || m.contains('prepayment')) {
        // A project billing problem the user can't fix; log it for the developer.
        debugPrint('Gemini billing error: ${e.message}');
        throw const GenieException(
          'Genie is unavailable',
          'The AI service is temporarily unavailable. Please try again later.',
          canRetry: false,
        );
      }
      throw GenieException('Genie hit a snag', _short(e.message));
    } on FormatException {
      throw const GenieException('Genie got muddled', 'The answer came back incomplete. Please try again.');
    }
  }

  static Map<String, dynamic> _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) throw const FormatException('empty');
    var s = raw.trim();
    if (s.startsWith('```')) s = s.replaceFirst(RegExp(r'^```[a-z]*\s*'), '').replaceFirst(RegExp(r'```\s*$'), '');
    final start = s.indexOf('{');
    final end = s.lastIndexOf('}');
    if (start < 0 || end <= start) throw const FormatException('no json');
    return Map<String, dynamic>.from(jsonDecode(s.substring(start, end + 1)) as Map);
  }

  static String _short(String m) => m.length > 160 ? '${m.substring(0, 160)}…' : m;

  static String _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in utf8.encode(s)) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(36);
  }

  static String _slug(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');

  Recipe _toRecipe(Map<String, dynamic> j, {required String id, required RecipeSource source, String? imageUrl}) {
    final ingredients = <RecipeIngredient>[];
    final swaps = <String, List<SafeSwap>>{};
    final usedIds = <String>{};

    for (final raw in (j['ingredients'] as List? ?? const [])) {
      final i = Map<String, dynamic>.from(raw as Map);
      final name = (i['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      var iid = _slug(name);
      while (!usedIds.add(iid)) {
        iid = '${iid}_';
      }
      final ing = Ingredient(
        id: iid,
        name: name,
        category: ingredientCategories.contains(i['category']) ? i['category'] as String : 'Other',
        allergens: {
          for (final a in (i['allergens'] as List? ?? const []))
            if (Allergen.values.asNameMap()[a] != null) Allergen.values.asNameMap()[a]!,
        },
      );
      final note = (i['note'] as String?)?.trim();
      ingredients.add(RecipeIngredient(
        ing,
        (i['quantity'] as num?)?.toDouble() ?? 0,
        (i['unit'] as String?)?.trim() ?? '',
        note: note == null || note.isEmpty ? null : note,
      ));
      final s = i['safeSwaps'] as List?;
      if (s != null && s.isNotEmpty) {
        swaps[iid] = [
          for (final x in s)
            SafeSwap(
              replacement: Ingredient(
                id: _slug((x as Map)['name'] as String? ?? 'swap'),
                name: (x['name'] as String? ?? '').trim(),
                category: 'Free-from',
                allergens: {
                  for (final a in (x['allergens'] as List? ?? const []))
                    if (Allergen.values.asNameMap()[a] != null) Allergen.values.asNameMap()[a]!,
                },
              ),
              why: (x['why'] as String? ?? '').trim(),
            ),
        ]..removeWhere((x) => x.replacement.name.isEmpty);
      }
    }

    final steps = <RecipeStep>[
      for (final raw in (j['steps'] as List? ?? const []))
        if (((raw as Map)['instruction'] as String? ?? '').trim().isNotEmpty)
          RecipeStep(
            instruction: (raw['instruction'] as String).trim(),
            durationSec: ((raw['durationSec'] as num?)?.toInt() ?? 0).clamp(0, 6 * 3600),
            kind: StepKind.values.asNameMap()[raw['kind']] ?? StepKind.cook,
            tip: (raw['tip'] as String?)?.trim().isEmpty == true ? null : (raw['tip'] as String?)?.trim(),
            videoTimestampSec: (raw['videoTimestampSec'] as num?)?.toInt(),
          ),
    ];

    if (ingredients.isEmpty || steps.isEmpty) {
      throw const GenieException('Genie got muddled', 'The recipe came back incomplete. Please try again.');
    }

    final n = Map<String, dynamic>.from((j['nutrition'] as Map?) ?? const {});
    return Recipe(
      id: id,
      title: (j['title'] as String?)?.trim() ?? 'Untitled dish',
      subtitle: (j['subtitle'] as String?)?.trim() ?? '',
      emoji: (j['emoji'] as String?)?.trim().isNotEmpty == true ? (j['emoji'] as String).trim() : '🍽️',
      imageUrl: imageUrl,
      servings: ((j['servings'] as num?)?.toInt() ?? 2).clamp(1, 12),
      totalMinutes: ((j['totalMinutes'] as num?)?.toInt() ??
              steps.fold<int>(0, (s, x) => s + x.durationSec) ~/ 60)
          .clamp(1, 600),
      nutrition: Nutrition.fromJson(n),
      difficulty: Difficulty.values.asNameMap()[j['difficulty']] ?? Difficulty.easy,
      costPerServing: (j['costPerServingGbp'] as num?)?.toDouble() ?? 0,
      cuisine: (j['cuisine'] as String?)?.trim() ?? '',
      ingredients: ingredients,
      steps: steps,
      tools: List<String>.from(j['tools'] as List? ?? const []),
      tags: {for (final t in (j['tags'] as List? ?? const [])) (t as String).toLowerCase()},
      diets: {
        for (final d in (j['diets'] as List? ?? const []))
          if (DietType.values.asNameMap()[d] != null) DietType.values.asNameMap()[d]!,
      },
      swaps: swaps,
      source: source,
      createdAt: DateTime.now(),
    );
  }
}

/// A multi-turn conversation with Genie during cooking.
class CookingChat {
  CookingChat._(this._session, this._service);
  final ChatSession _session;
  final GenieService _service;

  Future<String> ask(String question, {required int stepIndex, required String stepText}) =>
      _service._run(() async {
        final res = await _session.sendMessage(Content.text(
          stepIndex >= 0 ? 'I\'m on step ${stepIndex + 1}: "$stepText". $question' : question,
        ));
        final t = res.text?.trim();
        if (t == null || t.isEmpty) throw const FormatException('empty');
        return t;
      });
}
