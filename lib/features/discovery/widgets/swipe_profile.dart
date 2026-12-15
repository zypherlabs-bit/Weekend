// Data model for the discovery swipe deck.
//
// Split out of `swipe_deck.dart` (F-007) so the deck gesture/animation
// logic, the profile card rendering, and the plain data model each live in
// their own file and can be read and tested independently.

enum SwipeDirection { like, pass, superLike }

/// A single candidate shown in the discovery deck, enriched with the display
/// fields the premium card needs.
class SwipeProfile {
  const SwipeProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.photoUrls,
    this.subtitle,
    this.distanceDisplay,
    this.city,
    this.isPhotoVerified = false,
    this.relationshipIntent,
    this.interests = const [],
  });

  final String id;
  final String name;
  final int age;
  final List<String> photoUrls;
  final String? subtitle;

  /// Privacy-safe distance label from the server (e.g. "12 km away", "Nearby").
  /// Never raw coordinates.
  final String? distanceDisplay;
  final String? city;
  final bool isPhotoVerified;
  final String? relationshipIntent;
  final List<String> interests;
}
