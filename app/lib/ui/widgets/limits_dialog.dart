import 'package:flutter/material.dart';

/// One limit the user may set. Leaving the field empty turns it off.
class LimitField {
  const LimitField(this.label, this.value, this.min, this.max);

  final String label;
  final int? value;
  final int min;
  final int max;
}

/// Returns the new values in field order, or null when cancelled.
class LimitsDialog extends StatefulWidget {
  const LimitsDialog({super.key, required this.fields});

  final List<LimitField> fields;

  @override
  State<LimitsDialog> createState() => _LimitsDialogState();
}

class _LimitsDialogState extends State<LimitsDialog> {
  late final List<TextEditingController> _inputs = [
    for (final field in widget.fields)
      TextEditingController(text: field.value?.toString() ?? ''),
  ];
  String? _error;

  @override
  void dispose() {
    for (final input in _inputs) {
      input.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = <int?>[];
    for (var i = 0; i < _inputs.length; i++) {
      final text = _inputs[i].text.trim();
      final field = widget.fields[i];
      final value = int.tryParse(text);
      if (text.isNotEmpty &&
          (value == null || value < field.min || value > field.max)) {
        setState(
          () => _error =
              '${field.label}: enter ${field.min} to ${field.max}, or leave empty',
        );
        return;
      }
      values.add(value);
    }
    if (values.length == 2) {
      final low = values[0];
      final high = values[1];
      if (low != null && high != null && low >= high) {
        setState(() => _error = 'The lower limit must be below the upper one');
        return;
      }
    }
    Navigator.pop(context, values);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your limits'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Used only to list readings in this app. Ask a clinician what is '
            'right for you.',
          ),
          for (var i = 0; i < _inputs.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                key: Key('limit-field-$i'),
                controller: _inputs[i],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: widget.fields[i].label,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
