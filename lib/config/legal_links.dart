/// Verified public policy pages for the Weekend app.
///
/// These are the GitHub Pages URLs that were confirmed reachable and are the
/// values also configured in `admin/data/policy.json`. They are deliberately
/// NOT the `weekend.app` domain: that domain is parked and does not serve any
/// policy document, so linking to it would break Google Play's privacy-policy
/// and account-deletion requirements.
///
/// If the operator later moves these pages to an owned canonical domain, update
/// this file together with `admin/data/policy.json` and the store listing.
library;

class WeekendLegalLinks {
  const WeekendLegalLinks._();

  static const _base = 'https://zypherlabs-bit.github.io/Weekend/pages';

  static const privacyPolicy = '$_base/privacy.html';
  static const termsOfService = '$_base/terms.html';
  static const accountDeletion = '$_base/delete-account.html';
  static const datingSafety = '$_base/dating-safety.html';
  static const childSafety = '$_base/child-safety.html';
  static const communityGuidelines = '$_base/community-guidelines.html';

  /// Ordered entries shown in Settings → Legal & safety information.
  ///
  /// The account-deletion entry is intentionally present: Google Play requires
  /// a publicly reachable deletion page in addition to the in-app deletion flow.
  static const entries = <({String label, String url})>[
    (label: 'Privacy Policy', url: privacyPolicy),
    (label: 'Terms of Service', url: termsOfService),
    (label: 'Delete Your Account', url: accountDeletion),
    (label: 'Dating Safety', url: datingSafety),
    (label: 'Child Safety Standards', url: childSafety),
    (label: 'Community Guidelines', url: communityGuidelines),
  ];
}
