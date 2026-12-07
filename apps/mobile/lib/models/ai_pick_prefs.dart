import 'event_taxonomy.dart';

/// Screen-1 companion choice for AI Pick-N-Go Tokyo.
enum AiPickWho { solo, couple, friends, aiChoice }

/// Screen-1 duration band → date-range seed (no invented travel times).
enum AiPickDuration { dayTrip, overnight, weekend, aiChoice }

/// Screen-1 vibe → taxonomy filter (ADR-007: ranking only, no invented fees).
enum AiPickVibe { neonNight, foodie, templeTradition, naturePark, aiChoice }

class AiPickPrefs {
  const AiPickPrefs({
    this.who = AiPickWho.aiChoice,
    this.duration = AiPickDuration.aiChoice,
    this.vibe = AiPickVibe.aiChoice,
  });

  final AiPickWho who;
  final AiPickDuration duration;
  final AiPickVibe vibe;

  AiPickPrefs copyWith({
    AiPickWho? who,
    AiPickDuration? duration,
    AiPickVibe? vibe,
  }) {
    return AiPickPrefs(
      who: who ?? this.who,
      duration: duration ?? this.duration,
      vibe: vibe ?? this.vibe,
    );
  }

  /// Deterministic date window starting tomorrow (JST calendar dates).
  ({DateTime start, DateTime end}) resolveDateRange({DateTime? now}) {
    final n = now ?? DateTime.now();
    final start = DateTime(n.year, n.month, n.day).add(const Duration(days: 1));
    final days = switch (duration) {
      AiPickDuration.dayTrip => 1,
      AiPickDuration.overnight => 2,
      AiPickDuration.weekend => 3,
      AiPickDuration.aiChoice => 2,
    };
    final end = start.add(Duration(days: days - 1));
    return (start: start, end: end);
  }

  /// Taxonomy IDs for event filtering; empty = no category gate.
  List<String> resolveCategoryIds() {
    final vibeResolved = vibe == AiPickVibe.aiChoice ? AiPickVibe.foodie : vibe;
    return switch (vibeResolved) {
      AiPickVibe.neonNight => ['ENTERTAINMENT', 'MUSIC', 'ART_CULTURE'],
      AiPickVibe.foodie => EventTaxonomy.expandUxBuckets(const ['UX_SHOPPING']),
      AiPickVibe.templeTradition => ['FESTIVAL', 'ART_CULTURE', 'COMMUNITY'],
      AiPickVibe.naturePark => EventTaxonomy.expandUxBuckets(const ['UX_NATURE']),
      AiPickVibe.aiChoice => const [],
    };
  }

  String whoL10nKey() => switch (who) {
        AiPickWho.solo => 'aiWhoSolo',
        AiPickWho.couple => 'aiWhoCouple',
        AiPickWho.friends => 'aiWhoFriends',
        AiPickWho.aiChoice => 'aiChoice',
      };

  String durationL10nKey() => switch (duration) {
        AiPickDuration.dayTrip => 'aiDurationDay',
        AiPickDuration.overnight => 'aiDurationOvernight',
        AiPickDuration.weekend => 'aiDurationWeekend',
        AiPickDuration.aiChoice => 'aiChoice',
      };

  String vibeL10nKey() => switch (vibe) {
        AiPickVibe.neonNight => 'aiVibeNeon',
        AiPickVibe.foodie => 'aiVibeFoodie',
        AiPickVibe.templeTradition => 'aiVibeTemple',
        AiPickVibe.naturePark => 'aiVibeNature',
        AiPickVibe.aiChoice => 'aiChoice',
      };

  String vibeTag() => switch (vibe == AiPickVibe.aiChoice ? AiPickVibe.foodie : vibe) {
        AiPickVibe.neonNight => '#Neon',
        AiPickVibe.foodie => '#Foodie',
        AiPickVibe.templeTradition => '#Tradition',
        AiPickVibe.naturePark => '#Nature',
        AiPickVibe.aiChoice => '#AI',
      };
}
