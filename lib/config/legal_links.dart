/// Public policy documents for Weekend.
///
/// These point only at the verified GitHub Pages copies. The parked
/// `weekend.app` domain is intentionally never used: it is not an owned,
/// operational domain and must not be presented as the privacy or
/// account-deletion resource. When the owner publishes the policies on a
/// canonical owned domain, update [baseUrl] in this single file (and the
/// store listing) - no other call site changes.
class WeekendLegalLinks {
  const WeekendLegalLinks._();

  static const String baseUrl =
      'https://zypherlabs-bit.github.io/Weekend/pages';

  static const String privacyPolicy = '$baseUrl/privacy.html';
  static const String termsOfService = '$baseUrl/terms.html';
  static const String accountDeletion = '$baseUrl/delete-account.html';
  static const String datingSafety = '$baseUrl/dating-safety.html';
  static const String childSafety = '$baseUrl/child-safety.html';
  static const String communityGuidelines =
      '$baseUrl/community-guidelines.html';

  static const List<WeekendLegalLink> entries = [
    WeekendLegalLink('Privacy Policy', privacyPolicy),
    WeekendLegalLink('Terms of Service', termsOfService),
    WeekendLegalLink('Request Account Deletion', accountDeletion),
    WeekendLegalLink('Dating Safety Policy', datingSafety),
    WeekendLegalLink('Child Safety Standards', childSafety),
    WeekendLegalLink('Community Guidelines', communityGuidelines),
  ];
}

/// One labelled public policy link.
class WeekendLegalLink {
  final String label;
  final String url;

  const WeekendLegalLink(this.label, this.url);
}
