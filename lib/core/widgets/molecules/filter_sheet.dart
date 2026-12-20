import 'package:flutter/material.dart';

import '../../../models/models.dart';
import '../atoms/weekend_button.dart' show WeekendButton, WeekendButtonVariant;
import '../atoms/weekend_chip.dart';
import '../../../core/theme/app_radii.dart';

/// Discovery filter sheet with age range, distance, location, interests, and relationship preferences.
class FilterSheet extends StatefulWidget {
  final SearchFilters initialFilters;
  final VoidCallback? onApply;
  final VoidCallback? onReset;
  final VoidCallback? onCancel;

  const FilterSheet({
    super.key,
    required this.initialFilters,
    this.onApply,
    this.onReset,
    this.onCancel,
  });

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late SearchFilters _filters;
  late RangeValues _ageRange;
  late double _distance;
  final TextEditingController _cityController = TextEditingController();
  final Set<String> _selectedGenders = {};
  final Set<String> _selectedInterestedIn = {};
  final Set<String> _selectedRelationshipIntents = {};
  final Set<String> _selectedInterests = {};
  final Set<String> _selectedLanguages = {};
  String? _selectedSmoking;
  String? _selectedDrinking;
  String? _selectedExercise;
  String? _selectedChildren;
  String? _selectedPets;

  @override
  void initState() {
    super.initState();
    _filters = widget.initialFilters;
    _ageRange = RangeValues(
      _filters.ageMin?.toDouble() ?? 18,
      _filters.ageMax?.toDouble() ?? 65,
    );
    _distance = _filters.maxDistanceKm;
    _cityController.text = _filters.searchCity ?? '';
    _selectedGenders.addAll(_filters.genders);
    _selectedInterestedIn.addAll(_filters.interestedIn);
    _selectedRelationshipIntents.addAll(_filters.relationshipIntents);
    _selectedInterests.addAll(_filters.interests);
    _selectedLanguages.addAll(_filters.languages);
    _selectedSmoking = _filters.smoking;
    _selectedDrinking = _filters.drinking;
    _selectedExercise = _filters.exercise;
    _selectedChildren = _filters.children;
    _selectedPets = _filters.pets;
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 42,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            decoration: BoxDecoration(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(999),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Row(
              children: [
                Text(
                  'Discovery Filters',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _resetFilters,
                  child: const Text('Reset'),
                ),
              ],
            ),
          ),

          // Scrollable content
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Age range
                  _buildSectionTitle('Age Range', theme),
                  const SizedBox(height: 12),
                  RangeSlider(
                    values: _ageRange,
                    min: 18,
                    max: 65,
                    divisions: 47,
                    labels: RangeLabels(
                      '${_ageRange.start.round()}',
                      '${_ageRange.end.round()}',
                    ),
                    onChanged: (values) => setState(() => _ageRange = values),
                  ),
                  Text(
                    '${_ageRange.start.round()} - ${_ageRange.end.round()} years',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Distance
                  _buildSectionTitle('Distance', theme),
                  const SizedBox(height: 12),
                  Text(
                    '${_distance.round()} km',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Slider(
                    value: _distance,
                    min: 5,
                    max: 100,
                    divisions: 19,
                    label: '${_distance.round()} km',
                    onChanged: (value) => setState(() => _distance = value),
                  ),
                  const SizedBox(height: 24),

                  // City
                  _buildSectionTitle('City (optional)', theme),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _cityController,
                    decoration: InputDecoration(
                      hintText: 'Enter city name',
                      prefixIcon: const Icon(Icons.location_city_rounded),
                      border: OutlineInputBorder(
                        borderRadius: WeekendRadius.mdRadius,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Genders
                  _buildSectionTitle('Genders', theme),
                  const SizedBox(height: 12),
                  _buildChipGroup(
                    options: [
                      'Man',
                      'Woman',
                      'Non-binary',
                      'Prefer not to say',
                    ],
                    selected: _selectedGenders,
                    onChanged: (value) => setState(() {
                      if (_selectedGenders.contains(value)) {
                        _selectedGenders.remove(value);
                      } else {
                        _selectedGenders.add(value);
                      }
                    }),
                  ),
                  const SizedBox(height: 24),

                  // Interested in
                  _buildSectionTitle('Interested In', theme),
                  const SizedBox(height: 12),
                  _buildChipGroup(
                    options: [
                      'Man',
                      'Woman',
                      'Non-binary',
                      'Prefer not to say',
                    ],
                    selected: _selectedInterestedIn,
                    onChanged: (value) => setState(() {
                      if (_selectedInterestedIn.contains(value)) {
                        _selectedInterestedIn.remove(value);
                      } else {
                        _selectedInterestedIn.add(value);
                      }
                    }),
                  ),
                  const SizedBox(height: 24),

                  // Relationship intents
                  _buildSectionTitle('Relationship Intent', theme),
                  const SizedBox(height: 12),
                  _buildChipGroup(
                    options: [
                      'Dating',
                      'Long-term relationship',
                      'New people & Friendships',
                      'Dating & Weekend Plans',
                    ],
                    selected: _selectedRelationshipIntents,
                    onChanged: (value) => setState(() {
                      if (_selectedRelationshipIntents.contains(value)) {
                        _selectedRelationshipIntents.remove(value);
                      } else {
                        _selectedRelationshipIntents.add(value);
                      }
                    }),
                  ),
                  const SizedBox(height: 24),

                  // Interests
                  _buildSectionTitle('Interests', theme),
                  const SizedBox(height: 12),
                  _buildChipGroup(
                    options: _allInterests(),
                    selected: _selectedInterests,
                    onChanged: (value) => setState(() {
                      if (_selectedInterests.contains(value)) {
                        _selectedInterests.remove(value);
                      } else {
                        _selectedInterests.add(value);
                      }
                    }),
                    maxSelected: 5,
                  ),
                  const SizedBox(height: 24),

                  // Languages
                  _buildSectionTitle('Languages', theme),
                  const SizedBox(height: 12),
                  _buildChipGroup(
                    options: _allLanguages(),
                    selected: _selectedLanguages,
                    onChanged: (value) => setState(() {
                      if (_selectedLanguages.contains(value)) {
                        _selectedLanguages.remove(value);
                      } else {
                        _selectedLanguages.add(value);
                      }
                    }),
                  ),
                  const SizedBox(height: 24),

                  // Lifestyle
                  _buildSectionTitle('Lifestyle', theme),
                  const SizedBox(height: 12),
                  _buildLifestyleChips(),
                  const SizedBox(height: 32),

                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: WeekendButton(
                          label: 'Cancel',
                          onPressed: widget.onCancel,
                          variant: WeekendButtonVariant.secondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WeekendButton(
                          label: 'Apply Filters',
                          onPressed: _applyFilters,
                          variant: WeekendButtonVariant.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, ThemeData theme) {
    return Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface,
      ),
    );
  }

  Widget _buildChipGroup({
    required List<String> options,
    required Set<String> selected,
    required ValueChanged<String> onChanged,
    int? maxSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = selected.contains(option);
        final disabled =
            maxSelected != null &&
            selected.length >= maxSelected &&
            !isSelected;

        return WeekendChip(
          label: option,
          selected: isSelected,
          onTap: disabled ? null : () => onChanged(option),
        );
      }).toList(),
    );
  }

  Widget _buildLifestyleChips() {
    return Column(
      children: [
        _buildSingleChoiceRow(
          'Smoking',
          ['Never', 'Social', 'Regular', 'Former', 'Prefer not to say'],
          _selectedSmoking,
          (v) => setState(() => _selectedSmoking = v),
        ),
        const SizedBox(height: 12),
        _buildSingleChoiceRow(
          'Drinking',
          ['Never', 'Socially', 'Regularly', 'Prefer not to say'],
          _selectedDrinking,
          (v) => setState(() => _selectedDrinking = v),
        ),
        const SizedBox(height: 12),
        _buildSingleChoiceRow(
          'Exercise',
          ['Often', 'Sometimes', 'Rarely', 'Prefer not to say'],
          _selectedExercise,
          (v) => setState(() => _selectedExercise = v),
        ),
        const SizedBox(height: 12),
        _buildSingleChoiceRow(
          'Pets',
          ['Dog', 'Cat', 'Bird', 'Fish', 'No pets', 'Prefer not to say'],
          _selectedPets,
          (v) => setState(() => _selectedPets = v),
        ),
        const SizedBox(height: 12),
        _buildSingleChoiceRow(
          'Children',
          ['No', 'Yes', 'Prefer not to say'],
          _selectedChildren,
          (v) => setState(() => _selectedChildren = v),
        ),
      ],
    );
  }

  Widget _buildSingleChoiceRow(
    String title,
    List<String> options,
    String? selected,
    ValueChanged<String> onChanged,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = selected == option;
            return WeekendChip(
              label: option,
              selected: isSelected,
              onTap: () => onChanged(option),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _applyFilters() {
    _filters = _filters.copyWith(
      maxDistanceKm: _distance,
      searchCity: _cityController.text.trim().isEmpty
          ? null
          : _cityController.text.trim(),
      genders: _selectedGenders.toList(),
      interestedIn: _selectedInterestedIn.toList(),
      ageMin: _ageRange.start.round(),
      ageMax: _ageRange.end.round(),
      relationshipIntents: _selectedRelationshipIntents.toList(),
      interests: _selectedInterests.toList(),
      languages: _selectedLanguages.toList(),
      smoking: _selectedSmoking,
      drinking: _selectedDrinking,
      exercise: _selectedExercise,
      children: _selectedChildren,
      pets: _selectedPets,
    );
    widget.onApply?.call();
    Navigator.of(context).pop();
  }

  void _resetFilters() {
    setState(() {
      _filters = widget.initialFilters.cleared();
      _ageRange = const RangeValues(18, 65);
      _distance = widget.initialFilters.maxDistanceKm.toDouble();
      _cityController.clear();
      _selectedGenders.clear();
      _selectedInterestedIn.clear();
      _selectedRelationshipIntents.clear();
      _selectedInterests.clear();
      _selectedLanguages.clear();
      _selectedSmoking = null;
      _selectedDrinking = null;
      _selectedExercise = null;
      _selectedChildren = null;
      _selectedPets = null;
    });
    widget.onReset?.call();
  }

  List<String> _allInterests() => [
    'Coffee',
    'Music',
    'Travel',
    'Hiking',
    'Movies',
    'Gaming',
    'Art',
    'Sports',
    'Fitness',
    'Food',
    'Cooking',
    'Reading',
    'Photography',
    'Dancing',
    'Yoga',
    'Running',
    'Cycling',
    'Swimming',
    'Books',
    'Podcasts',
    'Technology',
    'Science',
    'History',
    'Nature',
  ];

  List<String> _allLanguages() => [
    'English',
    'Spanish',
    'French',
    'German',
    'Italian',
    'Portuguese',
    'Chinese',
    'Japanese',
    'Korean',
    'Hindi',
    'Arabic',
    'Russian',
    'Dutch',
    'Swedish',
    'Norwegian',
    'Danish',
    'Finnish',
    'Polish',
  ];
}

/// Shows the filter sheet as a modal bottom sheet.
Future<void> showFilterSheet({
  required BuildContext context,
  required SearchFilters initialFilters,
  VoidCallback? onApply,
  VoidCallback? onReset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => FilterSheet(
      initialFilters: initialFilters,
      onApply: onApply,
      onReset: onReset,
      onCancel: () => Navigator.of(context).pop(),
    ),
  );
}
