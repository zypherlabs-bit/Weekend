import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../repositories/engagement_repository.dart';
import '../../core/theme/app_colors.dart';

/// In-app support backed by real `support_tickets` rows (migration 033).
///
/// A ticket appears in "My tickets" only after the server returned the
/// inserted row — there is no optimistic "submitted" state, so the list can
/// never show something that was not actually persisted. Safety and scam
/// reports are prioritised by the server, which the ticket's own priority
/// column then reports back.
class SupportDialog extends StatefulWidget {
  const SupportDialog({super.key});

  @override
  State<SupportDialog> createState() => _SupportDialogState();
}

class _SupportDialogState extends State<SupportDialog> {
  final SupportRepository _repository = SupportRepository();

  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _detailsController = TextEditingController();

  // Must match the support_tickets.category CHECK constraint in migration 033:
  // ('account', 'safety', 'scam', 'bug', 'billing', 'other').
  static const _categories = <(String, String)>[
    ('account', 'Question about the app'),
    ('safety', 'Safety concern'),
    ('scam', 'Report a scam'),
    ('bug', 'Technical problem'),
    ('other', 'Something else'),
  ];

  String _category = 'account';

  List<SupportTicket> _tickets = const [];
  bool _loadingTickets = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    final tickets = await _repository.fetchMyTickets();
    if (!mounted) return;
    setState(() {
      _tickets = tickets;
      _loadingTickets = false;
    });
  }

  Future<void> _submit() async {
    final subject = _subjectController.text.trim();
    final details = _detailsController.text.trim();
    if (subject.isEmpty || details.isEmpty) return;
    setState(() => _submitting = true);
    // Returns the persisted ticket or null; anything null means the server
    // refused and the user is told, with their text preserved for a retry.
    final ticket = await _repository.submitTicket(
      category: _category,
      subject: subject,
      details: details,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ticket == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your report could not be submitted. Check your connection and try again.',
          ),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }
    _subjectController.clear();
    _detailsController.clear();
    setState(() {
      _tickets = [ticket, ..._tickets];
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Ticket received — status: ${ticket.status}'
          '${ticket.priority == 'high' ? ' (marked high priority)' : ''}.',
        ),
        backgroundColor: AppColors.onlineGreen,
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'resolved':
        return AppColors.onlineGreen;
      case 'in_progress':
        return Theme.of(context).colorScheme.tertiary;
      case 'high':
        return AppColors.errorRed;
      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Support',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Reports reach the Weekend moderations team; safety and scam '
              'reports are handled first.',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
            SizedBox(height: 12),
            DropdownButtonFormField<String>(
              dropdownColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              initialValue: _category,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'Category',
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                labelStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide.none,
                ),
              ),
              items: [
                for (final (value, label) in _categories)
                  DropdownMenuItem(value: value, child: Text(label)),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _category = value);
              },
            ),
            SizedBox(height: 10),
            TextField(
              controller: _subjectController,
              maxLength: 80,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'Subject',
                counterStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                labelStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 10),
            TextField(
              controller: _detailsController,
              maxLength: 1000,
              maxLines: 4,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'What happened?',
                counterStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                labelStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: _submitting
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : TextButton(
                      onPressed: () {
                        final subject = _subjectController.text.trim();
                        final details = _detailsController.text.trim();
                        if (subject.isEmpty || details.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Add a subject and describe what happened.',
                              ),
                            ),
                          );
                          return;
                        }
                        _submit();
                      },
                      child: Text(
                        'Send report',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                    ),
            ),
            Divider(color: Theme.of(context).colorScheme.outlineVariant),
            Text(
              _loadingTickets
                  ? 'Checking your previous reports…'
                  : _tickets.isEmpty
                  ? 'No support tickets yet.'
                  : 'Your tickets (${_tickets.length})',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            SizedBox(height: 4),
            for (final ticket in _tickets.take(5))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  ticket.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${ticket.category} · '
                  '${DateTime.fromMillisecondsSinceEpoch(ticket.createdAtMs).toLocal().toString().split(' ').first}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                trailing: Text(
                  ticket.status,
                  style: TextStyle(
                    color: _statusColor(ticket.status),
                    fontSize: 12,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Close',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
