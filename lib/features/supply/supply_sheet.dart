// SPDX-License-Identifier: GPL-3.0-or-later
//
// Stock and prescription of one treatment: add a box, correct the count,
// alert threshold, end date of the prescription.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/widgets.dart';
import '../../l10n/l10n.dart';

Future<void> showSupplySheet(BuildContext context, Treatment t) {
  final s = AppScope.of(context);
  return showLubioSheet<void>(
    context,
    title: context.l10n.stockAndPrescription,
    subtitle: s.displayName(t),
    child: _SupplyPanel(id: t.id),
  );
}

class _SupplyPanel extends StatelessWidget {
  const _SupplyPanel({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final t = s.byId(id);
    if (t == null) return const SizedBox();
    final stock = s.stockOf(t);
    final runOut = s.runOutDay(t);
    final low = s.stockLow(t);
    final rxEnd = t.prescriptionEnd == null ? null : parseDay(t.prescriptionEnd!);
    final rxSoon = rxEnd != null && !dateOnly(s.now).isBefore(prescriptionAlertDay(t)!);
    final lastCovered = runOut == null ? null : DateTime(runOut.year, runOut.month, runOut.day - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: (low ? k.mandarin : k.accent).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: (low ? k.mandarin : k.accentText).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Text('$stock', style: lubioText(30, weight: FontWeight.w700, display: true, color: k.text, tabular: true)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.stockUnits(stock), style: lubioText(13, weight: FontWeight.w600, color: k.text)),
                    Text(
                      t.kind == RhythmKind.prn
                          ? context.l10n.onDemandTreatment
                          : lastCovered == null
                          ? context.l10n.coversYears
                          : stock == 0
                          ? context.l10n.outOfStock
                          : context.l10n.coversUntil(inlineDate(lastCovered)),
                      style: lubioText(12, color: low ? k.mandarin : k.textSecondary),
                    ),
                  ],
                ),
              ),
              if (low) Icon(Icons.warning_amber_rounded, color: k.mandarin),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SheetButton(
          label: context.l10n.newBox(t.stockPerBox),
          trailing: '+',
          style: SheetButtonStyle.primary,
          onTap: () async {
            await s.setStock(t, stock + t.stockPerBox);
            if (context.mounted) showToast(context, context.l10n.stockNow(stock + t.stockPerBox));
          },
        ),
        SheetButton(
          label: context.l10n.correctCount,
          trailing: '›',
          onTap: () async {
            final v = await _askNumber(context, context.l10n.tabletsInStock, stock);
            if (v != null) await s.setStock(t, v);
          },
        ),
        SheetButton(
          label: context.l10n.tabletsPerBoxValue(t.stockPerBox),
          trailing: '›',
          onTap: () async {
            final v = await _askNumber(context, context.l10n.tabletsPerBox, t.stockPerBox);
            if (v != null && v > 0) await s.updateTreatment(t.copyWith(stockPerBox: v.clamp(1, 999)));
          },
        ),
        if (t.kind != RhythmKind.prn)
          _Setting(
            label: context.l10n.warnWhenLeft,
            value: context.l10n.nDays(t.stockAlertDays),
            onMinus: t.stockAlertDays > 1 ? () => s.updateTreatment(t.copyWith(stockAlertDays: t.stockAlertDays - 1)) : null,
            onPlus: t.stockAlertDays < 60 ? () => s.updateTreatment(t.copyWith(stockAlertDays: t.stockAlertDays + 1)) : null,
          ),
        const SizedBox(height: 14),
        Overline(context.l10n.prescription),
        const SizedBox(height: 8),
        Material(
          color: rxSoon ? k.mandarin.withValues(alpha: 0.1) : k.chip,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: rxSoon ? k.mandarin.withValues(alpha: 0.3) : k.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                helpText: context.l10n.prescriptionEnd,
                firstDate: DateTime(now.year - 1),
                lastDate: DateTime(now.year + 3),
                initialDate: rxEnd ?? DateTime(now.year, now.month + 3, now.day),
              );
              if (picked != null) {
                await s.updateTreatment(t.copyWith(prescriptionEnd: dayKey(picked)));
              }
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rxEnd == null ? context.l10n.addEndDate : context.l10n.endsOn(inlineDate(rxEnd)),
                          style: lubioText(14, weight: FontWeight.w600, color: rxSoon ? k.mandarin : k.text),
                        ),
                        if (rxEnd != null)
                          Text(
                            rxSoon ? context.l10n.planRenewal : context.l10n.tapToEdit,
                            style: lubioText(11, color: k.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  if (rxEnd != null)
                    IconButton(
                      tooltip: context.l10n.removeDate,
                      onPressed: () => s.updateTreatment(t.copyWith(clearPrescriptionEnd: true)),
                      icon: Icon(Icons.close_rounded, size: 18, color: k.textSecondary),
                    )
                  else
                    Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.event_outlined, size: 18, color: k.textSecondary)),
                ],
              ),
            ),
          ),
        ),
        if (rxEnd != null) ...[
          const SizedBox(height: 10),
          _Setting(
            label: context.l10n.warn,
            value: context.l10n.nDaysBefore(t.prescriptionAlertDays),
            onMinus: t.prescriptionAlertDays > 1
                ? () => s.updateTreatment(t.copyWith(prescriptionAlertDays: t.prescriptionAlertDays - 1))
                : null,
            onPlus: t.prescriptionAlertDays < 90
                ? () => s.updateTreatment(t.copyWith(prescriptionAlertDays: t.prescriptionAlertDays + 1))
                : null,
          ),
        ],
        if (!s.supplyAlerts)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.l10n.alertsInAppOnly,
              style: lubioText(11, color: k.textMuted),
            ),
          ),
      ],
    );
  }
}

class _Setting extends StatelessWidget {
  const _Setting({required this.label, required this.value, required this.onMinus, required this.onPlus});

  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(color: k.chip, borderRadius: BorderRadius.circular(16), border: Border.all(color: k.border)),
      child: Row(
        children: [
          Expanded(child: Text(label, style: lubioText(13, color: k.textSecondary))),
          const SizedBox(width: 10),
          ChipButton(label: '−', onTap: onMinus),
          Container(
            constraints: const BoxConstraints(minWidth: 124),
            alignment: Alignment.center,
            child: Text(value, style: lubioText(13, weight: FontWeight.w600, color: k.text, tabular: true)),
          ),
          ChipButton(label: '+', onTap: onPlus),
        ],
      ),
    );
  }
}

Future<int?> _askNumber(BuildContext context, String title, int initial) {
  final c = TextEditingController(text: '$initial');
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.cancel)),
        TextButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: Text(context.l10n.save)),
      ],
    ),
  );
}
