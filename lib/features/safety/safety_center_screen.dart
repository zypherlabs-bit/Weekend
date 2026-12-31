import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/weekend_provider.dart';
import '../../config/supabase_config.dart';
import '../profile/verification_dialog.dart';
import '../settings/settings_dialog.dart';
import '../../core/theme/app_colors.dart';

/// The privacy flags stored on the user's live `user_settings` row.
class _PrivacySettings {
  final bool showMeInSearch;
  final bool showDistance;
  final bool crossedPaths;
  final bool readReceipts;

  const _PrivacySettings({
    this.showMeInSearch = true,
    this.showDistance = true,
    this.crossedPaths = true,
    this.readReceipts = true,
  });
}

class SafetyCenterScreen extends ConsumerStatefulWidget {
  const SafetyCenterScreen({super.key});
  @override
  ConsumerState<SafetyCenterScreen> createState() => _SafetyCenterScreenState();
}

class _SafetyCenterScreenState extends ConsumerState<SafetyCenterScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        title: Text(
          'Safety Center',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Emergency banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Theme.of(context).colorScheme.primary,
                      AppColors.goldenPeach,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.emergency_rounded,
                      color: Theme.of(context).colorScheme.onSurface,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Emergency Assistance',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'If you\'re in immediate danger, contact emergency services.',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.9),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => _launchPhone('112'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurface,
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: const Text(
                        'Call 112',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Safety Tools
              _buildSectionTitle('Safety Tools'),
              const SizedBox(height: 12),
              _SafetyToolCard(
                icon: Icons.block_rounded,
                title: 'Blocked Users',
                subtitle: 'Manage users you\'ve blocked',
                color: Theme.of(context).colorScheme.primary,
                onTap: () => _showBlockedUsers(context),
              ),
              _SafetyToolCard(
                icon: Icons.flag_rounded,
                title: 'Report a User',
                subtitle: 'Report inappropriate behavior',
                color: AppColors.errorRed,
                onTap: () => _showReportDialog(context),
              ),
              _SafetyToolCard(
                icon: Icons.share_rounded,
                title: 'Share My Date',
                subtitle: 'Share plans with trusted contacts',
                color: Theme.of(context).colorScheme.tertiary,
                onTap: () => _showShareDateDialog(context),
              ),
              _SafetyToolCard(
                icon: Icons.verified_user_rounded,
                title: 'Photo Verification',
                subtitle: 'Verify your profile photo',
                color: AppColors.onlineGreen,
                onTap: () => _showVerificationDialog(context),
              ),
              _SafetyToolCard(
                icon: Icons.security_rounded,
                title: 'Account Security',
                subtitle: 'Manage sessions and passwords',
                color: AppColors.violet,
                onTap: () => _showAccountSecurity(context),
              ),
              _SafetyToolCard(
                icon: Icons.privacy_tip_rounded,
                title: 'Privacy Controls',
                subtitle: 'Manage your visibility and data',
                color: AppColors.violet,
                onTap: () => _showPrivacyControls(context),
              ),
              const SizedBox(height: 24),

              // Safety Tips
              _buildSectionTitle('Safety Tips'),
              const SizedBox(height: 12),
              _SafetyTipCard(
                title: 'Meet in Public Places',
                description:
                    'Always meet matches in well-lit, public locations for first dates.',
                icon: Icons.place_rounded,
              ),
              _SafetyTipCard(
                title: 'Tell Someone Your Plans',
                description:
                    'Share your date details with a friend or family member.',
                icon: Icons.share_rounded,
              ),
              _SafetyTipCard(
                title: 'Trust Your Instincts',
                description:
                    'If something feels off, leave the situation immediately.',
                icon: Icons.psychology_rounded,
              ),
              _SafetyTipCard(
                title: 'Keep Drinks in Sight',
                description:
                    'Never leave your drink unattended and don\'t accept drinks from strangers.',
                icon: Icons.local_bar_rounded,
              ),
              _SafetyTipCard(
                title: 'Video Chat First',
                description: 'Consider a video call before meeting in person.',
                icon: Icons.videocam_rounded,
              ),
              _SafetyTipCard(
                title: 'Protect Personal Info',
                description:
                    'Don\'t share your address, financial info, or workplace until you trust someone.',
                icon: Icons.lock_rounded,
              ),
              const SizedBox(height: 24),

              // Resources
              _buildSectionTitle('Helpful Resources'),
              const SizedBox(height: 12),
              _ResourceCard(
                title: 'Dating Safety Guide',
                description: 'Comprehensive guide to staying safe while dating',
                icon: Icons.menu_book_rounded,
                onTap: () => _launchUrl(
                  'https://www.rainn.org/articles/staying-safe-online-dating',
                ),
              ),
              _ResourceCard(
                title: 'Report Scams & Fraud',
                description: 'Learn how to identify and report romance scams',
                icon: Icons.warning_rounded,
                onTap: () => _launchUrl(
                  'https://www.consumer.ftc.gov/articles/romance-scams',
                ),
              ),
              _ResourceCard(
                title: 'Mental Health Support',
                description: 'Resources for emotional wellbeing',
                icon: Icons.favorite_rounded,
                onTap: () => _launchUrl('https://findahelpline.com/'),
              ),
              const SizedBox(height: 24),

              // App-specific safety features
              _buildSectionTitle('Weekend Safety Features'),
              const SizedBox(height: 12),
              _FeatureCard(
                title: 'Photo Verification',
                description:
                    'Verified profiles show a green badge. Request verification from matches.',
                icon: Icons.verified_rounded,
                color: AppColors.onlineGreen,
              ),
              _FeatureCard(
                title: 'Trust Score',
                description:
                    'Each profile has a trust score based on activity and community feedback.',
                icon: Icons.shield_rounded,
                color: Theme.of(context).colorScheme.tertiary,
              ),
              _FeatureCard(
                title: 'Crossed Paths Privacy',
                description:
                    'Location data is converted to geohash buckets — exact coordinates never shared.',
                icon: Icons.location_on_rounded,
                color: AppColors.violet,
              ),
              _FeatureCard(
                title: 'In-App Reporting',
                description:
                    'Report any profile, message, or photo directly from the app.',
                icon: Icons.flag_rounded,
                color: AppColors.errorRed,
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
      ),
    );
  }

  void _showBlockedUsers(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const _BlockedUsersDialog(),
    );
  }

  void _showReportDialog(BuildContext context) {
    final targetCtrl = TextEditingController();
    String? selectedReason;
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          title: Text(
            'Report a User',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Target user ID:',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: 8),
              TextField(
                controller: targetCtrl,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: 'Enter user ID to report',
                  hintStyle: TextStyle(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                  filled: true,
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Select a reason for reporting:',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: 8),
              ..._reportReasons.map(
                (reason) => ListTile(
                  title: Text(
                    reason,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    setDialogState(() => selectedReason = reason);
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: targetCtrl.text.isNotEmpty && selectedReason != null
                  ? () async {
                      final target = targetCtrl.text.trim();
                      final reason = selectedReason!;
                      Navigator.pop(context);
                      try {
                        await ref
                            .read(weekendProvider.notifier)
                            .reportUser(target, reason);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Report submitted: $reason'),
                              backgroundColor: AppColors.onlineGreen,
                            ),
                          );
                        }
                      } catch (e) {
                        // reportUser rethrows, so "Report submitted" is only
                        // ever shown for a write the database accepted.
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Your report could not be submitted. '
                                'Please try again.',
                              ),
                              backgroundColor: AppColors.errorRed,
                            ),
                          );
                        }
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              child: Text(
                'Submit',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  final List<String> _reportReasons = [
    'Inappropriate photos',
    'Harassment or bullying',
    'Spam or scam',
    'Fake profile',
    'Inappropriate messages',
    'Underage user',
    'Other',
  ];

  void _showShareDateDialog(BuildContext context) {
    final contactCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final timeCtrl = TextEditingController();
    var isSharing = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          title: Text(
            'Share My Date',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: contactCtrl,
                decoration: InputDecoration(
                  labelText: 'Contact Name',
                  labelStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  hintText: 'Who are you meeting?',
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: venueCtrl,
                decoration: InputDecoration(
                  labelText: 'Venue',
                  labelStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  hintText: 'Where are you meeting?',
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: timeCtrl,
                decoration: InputDecoration(
                  labelText: 'Time',
                  labelStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  hintText: 'When?',
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSharing ? null : () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: isSharing
                  ? null
                  : () async {
                      final contact = contactCtrl.text.trim();
                      final venue = venueCtrl.text.trim();
                      final time = timeCtrl.text.trim();
                      if (contact.isEmpty && venue.isEmpty && time.isEmpty) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Add at least a contact name, venue or time.',
                            ),
                            backgroundColor: AppColors.errorRed,
                          ),
                        );
                        return;
                      }
                      final summary = [
                        'Weekend date plan',
                        if (contact.isNotEmpty) 'Contact: $contact',
                        if (venue.isNotEmpty) 'Venue: $venue',
                        if (time.isNotEmpty) 'Time: $time',
                      ].join('\n');
                      setDialogState(() => isSharing = true);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        final result = await Share.share(summary);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              result.status == ShareResultStatus.success
                                  ? 'Plan shared.'
                                  : 'Sharing was cancelled.',
                            ),
                            backgroundColor:
                                result.status == ShareResultStatus.success
                                ? AppColors.onlineGreen
                                : null,
                          ),
                        );
                      } catch (_) {
                        setDialogState(() => isSharing = false);
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                              content: Text('Could not open the share sheet.'),
                              backgroundColor: AppColors.errorRed,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              child: Text(
                'Share',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      contactCtrl.dispose();
      venueCtrl.dispose();
      timeCtrl.dispose();
    });
  }

  /// Open the real server-backed verification flow instead of a decorative
  /// dialog that discarded the "Upload Photo" tap.
  void _showVerificationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const VerificationDialog(),
    );
  }

  void _showAccountSecurity(BuildContext context) {
    // '/settings' is not a registered route (the settings UI is a dialog opened
    // from Profile), so pushing it threw a GoRouter "no routes for location"
    // error instead of opening anything. Open the real settings surface.
    showDialog(context: context, builder: (context) => const SettingsDialog());
  }

  /// The current `user_settings` privacy flags, read from LIVE Supabase.
  Future<_PrivacySettings> _loadPrivacySettings() async {
    const fallback = _PrivacySettings();
    final client = SupabaseConfig.client;
    final userId = SupabaseConfig.currentUserId;
    if (client == null || userId == 'unauthenticated' || userId == 'me') {
      return fallback;
    }
    try {
      final row = await client
          .from('user_settings')
          .select(
            'show_me_in_search, show_distance_enabled, crossed_paths_enabled, '
            'read_receipts_enabled',
          )
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) return fallback;
      return _PrivacySettings(
        showMeInSearch: row['show_me_in_search'] as bool? ?? true,
        showDistance: row['show_distance_enabled'] as bool? ?? true,
        crossedPaths: row['crossed_paths_enabled'] as bool? ?? true,
        readReceipts: row['read_receipts_enabled'] as bool? ?? true,
      );
    } catch (e) {
      debugPrint('Could not load privacy settings: $e');
      return fallback;
    }
  }

  Future<void> _showPrivacyControls(BuildContext context) async {
    // Seeded from the live user_settings row instead of literals, and only
    // the columns the user actually toggled are written back. The previous
    // version hard-coded true/true/25/[] and silently overwrote the discovery
    // radius and gender preference the user had already set.
    final loaded = await _loadPrivacySettings();
    if (!context.mounted) return;

    var showMeInSearch = loaded.showMeInSearch;
    var showDistance = loaded.showDistance;
    var crossedPaths = loaded.crossedPaths;
    var readReceipts = loaded.readReceipts;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
            title: Text(
              'Privacy Controls',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _privacyTile(
                    'Show me in search',
                    'Allow others to find your profile',
                    showMeInSearch,
                    (v) => setDialogState(() => showMeInSearch = v),
                  ),
                  _privacyTile(
                    'Show distance',
                    'Show approximate distance to others',
                    showDistance,
                    (v) => setDialogState(() => showDistance = v),
                  ),
                  _privacyTile(
                    'Crossed paths',
                    "Match with people you've crossed paths with",
                    crossedPaths,
                    (v) => setDialogState(() => crossedPaths = v),
                  ),
                  _privacyTile(
                    'Read receipts',
                    'Let others see when you have read messages',
                    readReceipts,
                    (v) => setDialogState(() => readReceipts = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Close',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  final client = SupabaseConfig.client;
                  final userId = SupabaseConfig.currentUserId;
                  if (client == null ||
                      userId == 'unauthenticated' ||
                      userId == 'me') {
                    _toast(
                      'Privacy settings are not connected to a backend, so '
                      'nothing was saved.',
                      isError: true,
                    );
                    return;
                  }
                  try {
                    final updated = await client
                        .from('user_settings')
                        .upsert({
                          'user_id': userId,
                          'show_me_in_search': showMeInSearch,
                          'show_distance_enabled': showDistance,
                          'crossed_paths_enabled': crossedPaths,
                          'read_receipts_enabled': readReceipts,
                        })
                        .select('user_id')
                        .limit(1);
                    if (updated.isEmpty) {
                      throw StateError('The server saved nothing.');
                    }
                    _toast('Privacy settings saved');
                  } catch (e) {
                    debugPrint('Failed to save privacy settings: $e');
                    _toast(
                      'Privacy settings could not be saved. Please try again.',
                      isError: true,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
                child: Text(
                  'Save',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _privacyTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      title: Text(
        title,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
          fontSize: 12,
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: Theme.of(context).colorScheme.primary,
    );
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.errorRed : AppColors.onlineGreen,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }

  Future<void> _launchPhone(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _SafetyToolCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _SafetyToolCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SafetyTipCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  const _SafetyTipCard({
    required this.title,
    required this.description,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;
  const _ResourceCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.tertiary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: Theme.of(context).colorScheme.tertiary,
            size: 22,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          description,
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Icon(
          Icons.open_in_new_rounded,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  const _FeatureCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blocked-users dialog (Stateful so the list future is created once and
/// refreshed explicitly after an unblock — the previous FutureBuilder
/// recreated its future in build, refetching in a loop and never
/// reflecting unblocks, and rendered raw user ids as row titles.)
class _BlockedUsersDialog extends ConsumerStatefulWidget {
  const _BlockedUsersDialog();

  @override
  ConsumerState<_BlockedUsersDialog> createState() =>
      _BlockedUsersDialogState();
}

class _BlockedUsersDialogState extends ConsumerState<_BlockedUsersDialog> {
  late Future<Map<String, String>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, String>> _load() async {
    final ids = await ref.read(weekendProvider.notifier).loadBlockedUserIds();
    final byId = <String, String>{for (final id in ids) id: id};
    if (ids.isEmpty) return byId;
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final rows = await client
            .from('profiles')
            .select('id, display_name')
            .inFilter('id', ids);
        for (final row in rows as List) {
          final id = row['id']?.toString();
          final name = row['display_name']?.toString();
          if (id != null && name != null && name.isNotEmpty) {
            byId[id] = name;
          }
        }
      } catch (_) {
        // Names are a nicety; falling back to ids keeps unblock usable.
      }
    }
    return byId;
  }

  Future<void> _unblock(String id, String label) async {
    try {
      await ref.read(weekendProvider.notifier).unblockUser(id);
      if (!mounted) return;
      setState(() => _future = _load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unblocked: $label'),
          backgroundColor: AppColors.onlineGreen,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not unblock this user. Please try again.'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<Map<String, String>>(
      future: _future,
      builder: (context, snapshot) {
        final blocked = snapshot.data ?? const <String, String>{};
        return AlertDialog(
          backgroundColor: theme.colorScheme.surfaceContainerHigh,
          title: Text(
            'Blocked Users',
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
          content: snapshot.connectionState == ConnectionState.waiting
              ? Center(
                  child: CircularProgressIndicator(
                    color: theme.colorScheme.primary,
                  ),
                )
              : snapshot.hasError
              ? Text(
                  'Could not load your blocked users.\n${snapshot.error}',
                  style: TextStyle(color: AppColors.errorRed),
                )
              : blocked.isEmpty
              ? Text(
                  'No blocked users yet. Use the block button on any profile or in chat.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${blocked.length} blocked',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...blocked.entries.map(
                      (e) => ListTile(
                        title: Text(
                          e.value,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                        ),
                        trailing: TextButton.icon(
                          icon: Icon(
                            Icons.lock_open_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                            size: 18,
                          ),
                          label: const Text('Unblock'),
                          onPressed: () => _unblock(e.key, e.value),
                        ),
                      ),
                    ),
                  ],
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Close',
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ),
          ],
        );
      },
    );
  }
}
