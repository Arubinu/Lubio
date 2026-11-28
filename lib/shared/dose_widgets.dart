// SPDX-License-Identifier: GPL-3.0-or-later
//
// Quantity and strength of a dose, as prescribed. Lubio only records what
// the user enters: it never suggests a dose.

import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../core/format/format.dart';
import '../core/intake/intake_store.dart';
import '../core/model/treatment.dart';
import '../core/schedule/schedule.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// "Quantité par prise  − ½ comprimé +", by quarters.
class QuantityRow extends StatelessWidget {
  const QuantityRow({super.key, required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  static const _step = 0.25;
  static const _max = 20.0;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 0, 2, 0),
      decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(12), border: Border.all(color: k.border)),
      child: Row(
        children: [
          Expanded(child: Text(l.quantityPerDose, style: lubioText(13, color: k.textSecondary))),
          const SizedBox(width: 10),
          ChipButton(label: '−', onTap: value > _step ? () => onChanged(value - _step) : null),
          Container(
            constraints: const BoxConstraints(minWidth: 104),
            alignment: Alignment.center,
            child: Semantics(
              liveRegion: true,
              child: Text(
                doseLabel(l, DoseStep(from: '', quantity: value)),
                style: lubioText(13, weight: FontWeight.w600, color: k.text, tabular: true),
              ),
            ),
          ),
          ChipButton(label: '+', onTap: value < _max ? () => onChanged(value + _step) : null),
        ],
      ),
    );
  }
}

class StrengthField extends StatelessWidget {
  const StrengthField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    return TextField(
      controller: controller,
      style: lubioText(14, color: k.text),
      decoration: InputDecoration(
        labelText: l.strengthLabel,
        hintText: l.strengthHint,
        hintStyle: lubioText(14, color: k.textMuted),
        filled: true,
        fillColor: k.inner,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.accentText)),
      ),
    );
  }
}

/// New quantity / strength of [t], from a chosen day (today by default).
Future<DoseStep?> showDoseDialog(BuildContext context, Treatment t) {
  final s = AppScope.of(context);
  final current = t.doseOn(s.today);
  var quantity = current.quantity;
  var from = dateOnly(s.now);
  final strength = TextEditingController(text: current.strength ?? '');
  return showDialog<DoseStep>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final k = ctx.tokens;
        final l = ctx.l10n;
        return AlertDialog(
          title: Text(l.doseDialogTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                QuantityRow(value: quantity, onChanged: (v) => setState(() => quantity = v)),
                const SizedBox(height: 10),
                StrengthField(controller: strength),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(l.fromDate(inlineDate(from))),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: from,
                      firstDate: DateTime(from.year - 1),
                      lastDate: DateTime(from.year + 1, 12, 31),
                    );
                    if (picked != null) setState(() => from = picked);
                  },
                ),
                const SizedBox(height: 8),
                Text(l.doseKeepsHistory, style: lubioText(11, color: k.textMuted, height: 1.4)),
                if (t.doseSteps.length > 1) ...[
                  const SizedBox(height: 12),
                  Text(l.doseHistory, style: lubioText(12, weight: FontWeight.w600, color: k.textSecondary)),
                  const SizedBox(height: 4),
                  for (final x in t.doseSteps.reversed)
                    Text(
                      l.doseSince(inlineDate(parseDay(x.from)), doseLabel(l, x)),
                      style: lubioText(11, color: k.textSecondary, height: 1.5),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
            TextButton(
              onPressed: () => Navigator.pop(
                ctx,
                DoseStep(
                  from: dayKey(from),
                  quantity: quantity,
                  strength: strength.text.trim().isEmpty ? null : strength.text.trim(),
                ),
              ),
              child: Text(l.save),
            ),
          ],
        );
      },
    ),
  ).whenComplete(strength.dispose);
}
