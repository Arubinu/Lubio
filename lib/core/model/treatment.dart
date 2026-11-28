// SPDX-License-Identifier: GPL-3.0-or-later

import 'profile.dart';

/// How doses are planned.
enum RhythmKind {
  /// Active days then pause days (e.g. 21/7, 24/4), repeated.
  cyclic,

  /// Every day, no pause.
  daily,

  /// Every N days (e.g. 1 day out of 2).
  everyNDays,

  /// On demand, with a minimum interval chosen by the user.
  prn,
}

/// Colour of a pill: one of the presets or any custom colour.
class PillColor {
  const PillColor(this.argb, [this.name]);

  /// 0xAARRGGBB.
  final int argb;

  /// Name of a preset, null for a custom colour.
  final String? name;

  static const lime = PillColor(0xFFC8F169, 'lime');
  static const cobalt = PillColor(0xFF4F8BFF, 'cobalt');
  static const mandarin = PillColor(0xFFFF8A4C, 'mandarin');
  static const white = PillColor(0xFFE4E7EE, 'white');
  static const presets = [lime, cobalt, mandarin, white];

  bool get isCustom => name == null;

  /// Preset name, or `#rrggbb`.
  String toJson() => name ?? '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static PillColor fromJson(String? v) {
    if (v == null) return lime;
    if (v.startsWith('#')) {
      final rgb = int.tryParse(v.substring(1), radix: 16);
      return rgb == null ? lime : PillColor(0xFF000000 | rgb);
    }
    for (final p in presets) {
      if (p.name == v) return p;
    }
    return lime;
  }

  @override
  bool operator ==(Object other) => other is PillColor && other.argb == argb && other.name == name;

  @override
  int get hashCode => Object.hash(argb, name);
}

/// Id of the treatment linked to the reminders of the prototype.
const mainTreatmentId = 'main';

/// Most doses in one day (notification ids keep room for 10).
const maxDosesPerDay = 6;

/// Days without doses chosen by the user (hospital stay, a break decided
/// with the doctor…): no reminder, and not counted as missed.
class Suspension {
  const Suspension({required this.from, required this.to});

  /// First and last day, `yyyy-MM-dd`, both included.
  final String from;
  final String to;

  bool covers(String day) => from.compareTo(day) <= 0 && to.compareTo(day) >= 0;

  Map<String, Object?> toJson() => {'from': from, 'to': to};

  factory Suspension.fromJson(Map<String, Object?> j) => Suspension(from: j['from']! as String, to: j['to']! as String);

  @override
  bool operator ==(Object other) => other is Suspension && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

/// Quantity and strength of each dose, from [from] on. Kept as a history so
/// that a change never rewrites the past.
class DoseStep {
  const DoseStep({required this.from, this.quantity = 1, this.strength});

  /// First day, `yyyy-MM-dd`.
  final String from;

  /// Units per dose (0.5 = half a tablet).
  final double quantity;

  /// As written on the box or the prescription ("20 µg"), optional.
  final String? strength;

  Map<String, Object?> toJson() => {'from': from, 'quantity': quantity, 'strength': strength};

  factory DoseStep.fromJson(Map<String, Object?> j) => DoseStep(
    from: j['from']! as String,
    quantity: (j['quantity'] as num?)?.toDouble() ?? 1,
    strength: j['strength'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is DoseStep && other.from == from && other.quantity == quantity && other.strength == strength;

  @override
  int get hashCode => Object.hash(from, quantity, strength);
}

class Treatment {
  const Treatment({
    required this.id,
    required this.name,
    required this.alias,
    required this.kind,
    required this.startDate,
    this.activeDays = 21,
    this.pauseDays = 7,
    this.intervalDays = 2,
    this.minutes = 18 * 60,
    this.moreTimes = const [],
    this.doseSteps = const [],
    this.suspensions = const [],
    this.packAlert = false,
    this.minIntervalHours = 4,
    this.color = PillColor.lime,
    this.stockCount = 28,
    this.stockPerBox = 28,
    this.packSize,
    this.stockDate,
    this.toleranceMinutes = 120,
    this.stockAlertDays = 7,
    this.prescriptionEnd,
    this.prescriptionAlertDays = 14,
    this.reminders = true,
    this.profile = defaultProfileId,
  });

  final String id;
  final String name;

  /// Name shown in discreet mode.
  final String alias;
  final RhythmKind kind;

  /// First day of the regimen / of the first pack, `yyyy-MM-dd`.
  final String startDate;
  final int activeDays;
  final int pauseDays;
  final int intervalDays;

  /// Planned time of the first dose of the day, minutes after midnight.
  final int minutes;

  /// Times of the other doses of the day (several doses a day), sorted.
  final List<int> moreTimes;

  /// Quantity / strength history, oldest first (empty: 1 unit).
  final List<DoseStep> doseSteps;

  /// Periods without doses, sorted.
  final List<Suspension> suspensions;

  /// Notification the day before a new pack starts.
  final bool packAlert;
  final int minIntervalHours;
  final PillColor color;

  /// Units in stock at [stockDate]; current stock = this minus intakes since.
  final double stockCount;
  final int stockPerBox;

  /// Pills per pack (blister) for non-cyclic treatments, when a box holds
  /// several packs; null: one pack is one box.
  final int? packSize;
  final String? stockDate;

  /// Window chosen by the user around the planned time (default ± 2 h).
  /// Only used to display "on time / outside window", never as medical advice.
  final int toleranceMinutes;

  /// Alert when the stock covers this many planned days or fewer.
  final int stockAlertDays;

  /// Last day covered by the prescription, `yyyy-MM-dd` (optional).
  final String? prescriptionEnd;

  /// Alert this many days before [prescriptionEnd].
  final int prescriptionAlertDays;

  /// Notification reminders for this treatment (when reminders are on).
  final bool reminders;

  /// Person this treatment is for (see profile.dart).
  final String profile;

  bool get isMain => id == mainTreatmentId;

  /// Every planned time of the day, sorted.
  List<int> get times => [minutes, ...moreTimes];

  int get dosesPerDay => 1 + moreTimes.length;

  /// Quantity and strength of a dose taken on [day] (`yyyy-MM-dd`).
  DoseStep doseOn(String day) {
    var current = doseSteps.isEmpty ? const DoseStep(from: '') : doseSteps.first;
    for (final s in doseSteps) {
      if (s.from.compareTo(day) <= 0) current = s;
    }
    return current;
  }

  /// Same treatment with [times] (deduplicated, sorted, at least one).
  Treatment withTimes(List<int> times) {
    final sorted = {...times}.toList()..sort();
    return copyWith(minutes: sorted.first, moreTimes: sorted.skip(1).take(maxDosesPerDay - 1).toList());
  }

  /// Suspended on [day] (`yyyy-MM-dd`).
  bool suspendedOn(String day) => suspensions.any((s) => s.covers(day));

  /// Suspension covering [day], if any.
  Suspension? suspensionOn(String day) {
    for (final s in suspensions) {
      if (s.covers(day)) return s;
    }
    return null;
  }

  Treatment withSuspension(Suspension s) =>
      copyWith(suspensions: [...suspensions, s]..sort((a, b) => a.from.compareTo(b.from)));

  Treatment withoutSuspension(Suspension s) => copyWith(suspensions: [for (final x in suspensions) if (x != s) x]);

  /// Same treatment with a new quantity / strength from [step.from] on.
  Treatment withDoseStep(DoseStep step) {
    final steps = [for (final s in doseSteps) if (s.from != step.from) s, step]
      ..sort((a, b) => a.from.compareTo(b.from));
    return copyWith(doseSteps: steps);
  }

  Treatment copyWith({
    String? startDate,
    int? minutes,
    List<int>? moreTimes,
    List<DoseStep>? doseSteps,
    List<Suspension>? suspensions,
    bool? packAlert,
    int? intervalDays,
    double? stockCount,
    int? stockPerBox,
    String? stockDate,
    int? stockAlertDays,
    String? prescriptionEnd,
    bool clearPrescriptionEnd = false,
    int? prescriptionAlertDays,
    bool? reminders,
    PillColor? color,
    String? name,
    String? alias,
    String? profile,
  }) => Treatment(
    id: id,
    name: name ?? this.name,
    alias: alias ?? this.alias,
    kind: kind,
    startDate: startDate ?? this.startDate,
    activeDays: activeDays,
    pauseDays: pauseDays,
    intervalDays: intervalDays ?? this.intervalDays,
    minutes: minutes ?? this.minutes,
    moreTimes: moreTimes ?? this.moreTimes,
    doseSteps: doseSteps ?? this.doseSteps,
    suspensions: suspensions ?? this.suspensions,
    packAlert: packAlert ?? this.packAlert,
    minIntervalHours: minIntervalHours,
    color: color ?? this.color,
    stockCount: stockCount ?? this.stockCount,
    stockPerBox: stockPerBox ?? this.stockPerBox,
    packSize: packSize,
    stockDate: stockDate ?? this.stockDate,
    toleranceMinutes: toleranceMinutes,
    stockAlertDays: stockAlertDays ?? this.stockAlertDays,
    prescriptionEnd: clearPrescriptionEnd ? null : (prescriptionEnd ?? this.prescriptionEnd),
    prescriptionAlertDays: prescriptionAlertDays ?? this.prescriptionAlertDays,
    reminders: reminders ?? this.reminders,
    profile: profile ?? this.profile,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'alias': alias,
    'kind': kind.name,
    'startDate': startDate,
    'activeDays': activeDays,
    'pauseDays': pauseDays,
    'intervalDays': intervalDays,
    'minutes': minutes,
    'moreTimes': moreTimes,
    'doseSteps': [for (final s in doseSteps) s.toJson()],
    'suspensions': [for (final s in suspensions) s.toJson()],
    'packAlert': packAlert,
    'minIntervalHours': minIntervalHours,
    'color': color.toJson(),
    'stockCount': stockCount,
    'stockPerBox': stockPerBox,
    'packSize': packSize,
    'stockDate': stockDate,
    'toleranceMinutes': toleranceMinutes,
    'stockAlertDays': stockAlertDays,
    'prescriptionEnd': prescriptionEnd,
    'prescriptionAlertDays': prescriptionAlertDays,
    'reminders': reminders,
    if (profile != defaultProfileId) 'profile': profile,
  };

  factory Treatment.fromJson(Map<String, Object?> j) => Treatment(
    id: j['id']! as String,
    name: j['name']! as String,
    alias: j['alias']! as String,
    kind: RhythmKind.values.byName(j['kind']! as String),
    startDate: j['startDate']! as String,
    activeDays: j['activeDays'] as int? ?? 21,
    pauseDays: j['pauseDays'] as int? ?? 7,
    intervalDays: j['intervalDays'] as int? ?? 2,
    minutes: j['minutes'] as int? ?? 18 * 60,
    moreTimes: [for (final m in j['moreTimes'] as List? ?? const []) m as int],
    doseSteps: [for (final s in j['doseSteps'] as List? ?? const []) DoseStep.fromJson(s as Map<String, Object?>)],
    suspensions: [for (final s in j['suspensions'] as List? ?? const []) Suspension.fromJson(s as Map<String, Object?>)],
    packAlert: j['packAlert'] as bool? ?? false,
    minIntervalHours: j['minIntervalHours'] as int? ?? 4,
    color: PillColor.fromJson(j['color'] as String?),
    stockCount: (j['stockCount'] as num?)?.toDouble() ?? 28,
    stockPerBox: j['stockPerBox'] as int? ?? 28,
    packSize: j['packSize'] as int?,
    stockDate: j['stockDate'] as String?,
    toleranceMinutes: j['toleranceMinutes'] as int? ?? 120,
    stockAlertDays: j['stockAlertDays'] as int? ?? 7,
    prescriptionEnd: j['prescriptionEnd'] as String?,
    prescriptionAlertDays: j['prescriptionAlertDays'] as int? ?? 14,
    reminders: j['reminders'] as bool? ?? true,
    profile: j['profile'] as String? ?? defaultProfileId,
  );
}
