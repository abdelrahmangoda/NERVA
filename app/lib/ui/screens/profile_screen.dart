import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../profile/user_profile.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/bmi_scale.dart';
import '../widgets/cards.dart';

/// The Personal Profile form. It can be saved part-filled; the wearable can be
/// connected once every required answer is there.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _medications = TextEditingController();
  final _faintingDetails = TextEditingController();
  final _notes = TextEditingController();

  DateTime? _birth;
  Gender? _gender;
  Smoking? _smoking;
  Set<Condition> _conditions = {};
  Fainting? _fainting;
  Answer? _takesMedication;

  String? _nameError;
  String? _heightError;
  String? _weightError;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final saved = AppScope.of(context).profile.profile;
    _name.text = saved.fullName ?? '';
    _height.text = _text(saved.heightCm);
    _weight.text = _text(saved.weightKg);
    _medications.text = saved.medications ?? '';
    _faintingDetails.text = saved.faintingDetails ?? '';
    _notes.text = saved.notes ?? '';
    _birth = saved.birth;
    _gender = saved.gender;
    _smoking = saved.smoking;
    _conditions = {...saved.conditions};
    _fainting = saved.fainting;
    _takesMedication = saved.takesMedication;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _height,
      _weight,
      _medications,
      _faintingDetails,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _text(double? value) => value == null
      ? ''
      : value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);

  static double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  /// The value of a field if it is valid, otherwise null.
  static double? _valid(String text, bool Function(double) check) {
    final value = _number(text);
    return value != null && check(value) ? value : null;
  }

  UserProfile _draft() {
    String? optional(TextEditingController controller) {
      final text = controller.text.trim();
      return text.isEmpty ? null : text;
    }

    return UserProfile(
      fullName: optional(_name),
      birth: _birth,
      gender: _gender,
      heightCm: _valid(_height.text, validHeight),
      weightKg: _valid(_weight.text, validWeight),
      smoking: _smoking,
      conditions: _conditions,
      fainting: _fainting,
      faintingDetails: _fainting == Fainting.yes
          ? optional(_faintingDetails)
          : null,
      takesMedication: _takesMedication,
      medications: _takesMedication == Answer.yes
          ? optional(_medications)
          : null,
      notes: optional(_notes),
    );
  }

  bool _check() {
    final name = _name.text.trim();
    String? range(
      String text,
      bool Function(double) check,
      double low,
      double high,
      String unit,
    ) => text.trim().isEmpty || _valid(text, check) != null
        ? null
        : 'Enter a number from ${low.round()} to ${high.round()} $unit';

    setState(() {
      _nameError = name.isEmpty || validName(name)
          ? null
          : 'Enter at least 2 characters';
      _heightError = range(
        _height.text,
        validHeight,
        kMinHeightCm,
        kMaxHeightCm,
        'cm',
      );
      _weightError = range(
        _weight.text,
        validWeight,
        kMinWeightKg,
        kMaxWeightKg,
        'kg',
      );
    });
    return _nameError == null && _heightError == null && _weightError == null;
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_check()) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Check the highlighted fields.')),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = AppScope.of(context).profile;
    setState(() => _saving = true);
    final stored = await controller.save(_draft());
    if (!mounted) return;
    setState(() => _saving = false);
    final missing = controller.profile.missing;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          !stored
              ? 'Secure storage is not available. The profile is kept only '
                    'until the app closes.'
              : missing.isEmpty
              ? 'Profile saved and complete.'
              : 'Profile saved. Still needed: ${missing.join(', ')}.',
        ),
      ),
    );
  }

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 30),
      firstDate: DateTime(now.year - kMaxAge, now.month, now.day),
      lastDate: DateTime(now.year - 1, now.month, now.day),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Date of birth',
    );
    if (picked != null && mounted) setState(() => _birth = picked);
  }

  Widget _choices<T extends Enum>(
    String key,
    List<T> values,
    T? selected,
    String Function(T) label,
    ValueChanged<T> onSelected,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final value in values)
        ChoiceChip(
          key: Key('$key-${value.name}'),
          label: Text(label(value)),
          selected: value == selected,
          onSelected: (_) => setState(() => onSelected(value)),
        ),
    ],
  );

  Widget _question(String title, Widget answer) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        answer,
      ],
    ),
  );

  InputDecoration _decoration(String label, {String? error, String? suffix}) {
    final palette = context.palette;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(kControlRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      suffixText: suffix,
      filled: true,
      fillColor: palette.floating,
      border: border(palette.border),
      enabledBorder: border(palette.border),
      focusedBorder: border(palette.accent, 1.6),
    );
  }

  Widget _toggleCondition(Condition condition) => FilterChip(
    key: Key('condition-${condition.name}'),
    label: Text(condition.label),
    selected: _conditions.contains(condition),
    onSelected: (on) => setState(() {
      if (!on) {
        _conditions = {..._conditions}..remove(condition);
      } else if (condition.exclusive) {
        _conditions = {condition};
      } else {
        _conditions = {
          for (final other in _conditions)
            if (!other.exclusive) other,
          condition,
        };
      }
    }),
  );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final palette = context.palette;
    final draft = _draft();
    final birth = _birth;
    final age = draft.age(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Personal Profile')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${draft.completion}% complete',
                          key: const Key('profile-completion'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: draft.completion / 100,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          backgroundColor: palette.cardAlt,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          draft.isComplete
                              ? 'All required answers are filled in.'
                              : 'Still needed: ${draft.missing.join(', ')}.',
                          style: TextStyle(color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  if (app.profile.storageFailed) ...[
                    kGap,
                    Text(
                      'Secure storage is not available, so the profile cannot '
                      'be kept after the app closes.',
                      style: TextStyle(color: palette.danger),
                    ),
                  ],
                  const SectionTitle('About you'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('profile-name'),
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          maxLength: kMaxNameLength,
                          onChanged: (_) => setState(() => _nameError = null),
                          decoration: _decoration(
                            'Full name',
                            error: _nameError,
                          ),
                        ),
                        const SizedBox(height: 4),
                        OutlinedButton.icon(
                          key: const Key('profile-birth'),
                          onPressed: _pickBirth,
                          icon: const Icon(Icons.cake_outlined),
                          label: Text(
                            birth == null
                                ? 'Select date of birth'
                                : 'Born ${dateLabel(birth)} • age $age',
                          ),
                        ),
                        const SizedBox(height: 16),
                        _question(
                          'Gender',
                          _choices(
                            'gender',
                            Gender.values,
                            _gender,
                            (g) => g.label,
                            (g) => _gender = g,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SectionTitle('Body measurements'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (key, label, unit, controller, error) in [
                          (
                            'profile-height',
                            'Height',
                            'cm',
                            _height,
                            _heightError,
                          ),
                          (
                            'profile-weight',
                            'Weight',
                            'kg',
                            _weight,
                            _weightError,
                          ),
                        ]) ...[
                          TextField(
                            key: Key(key),
                            controller: controller,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp('[0-9.,]'),
                              ),
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onChanged: (_) => setState(() {
                              _heightError = null;
                              _weightError = null;
                            }),
                            decoration: _decoration(
                              label,
                              error: error,
                              suffix: unit,
                            ),
                          ),
                          kGap,
                        ],
                        BmiSummary(
                          bmi: draft.bmi,
                          age: age,
                          updated: app.profile.profile.measuredAt,
                        ),
                      ],
                    ),
                  ),
                  const SectionTitle('Health'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _question(
                          'Smoking',
                          _choices(
                            'smoking',
                            Smoking.values,
                            _smoking,
                            (s) => s.label,
                            (s) => _smoking = s,
                          ),
                        ),
                        _question(
                          'Chronic conditions (choose all that apply)',
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final condition in Condition.values)
                                _toggleCondition(condition),
                            ],
                          ),
                        ),
                        _question(
                          'Have you ever experienced unexplained fainting or '
                          'sudden loss of consciousness?',
                          _choices(
                            'fainting',
                            Fainting.values,
                            _fainting,
                            (a) => a.label,
                            (a) => _fainting = a,
                          ),
                        ),
                        Text(
                          'Leave out faints with an obvious cause.',
                          style: TextStyle(color: palette.muted, fontSize: 12),
                        ),
                        if (_fainting == Fainting.yes) ...[
                          kGap,
                          TextField(
                            key: const Key('profile-fainting-details'),
                            controller: _faintingDetails,
                            maxLength: kMaxTextLength,
                            maxLines: 4,
                            minLines: 2,
                            decoration: _decoration(
                              'Medical details (optional)',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SectionTitle('Medications and notes'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _question(
                          'Do you take any medication?',
                          _choices(
                            'medication',
                            Answer.values,
                            _takesMedication,
                            (a) => a.label,
                            (a) => _takesMedication = a,
                          ),
                        ),
                        if (_takesMedication == Answer.yes) ...[
                          TextField(
                            key: const Key('profile-medications'),
                            controller: _medications,
                            maxLength: kMaxTextLength,
                            maxLines: 3,
                            minLines: 1,
                            decoration: _decoration('Medications (optional)'),
                          ),
                          kGap,
                        ],
                        TextField(
                          key: const Key('profile-notes'),
                          controller: _notes,
                          maxLength: kMaxTextLength,
                          maxLines: 4,
                          minLines: 2,
                          decoration: _decoration('Other notes (optional)'),
                        ),
                      ],
                    ),
                  ),
                  kGap,
                  Text(
                    'Stored encrypted on this phone. It is not sent to the '
                    'wearable or to any service, and no model uses it yet.',
                    style: TextStyle(color: palette.muted),
                  ),
                  kGap,
                  FilledButton(
                    key: const Key('profile-save'),
                    onPressed: _saving ? null : _save,
                    child: const Text('Save Profile'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
