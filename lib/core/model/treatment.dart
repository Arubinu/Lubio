// SPDX-License-Identifier: GPL-3.0-or-later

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

enum PillColor { lime, cobalt, mandarin, white }

/// Id of the treatment linked to the reminders of the prototype.
const mainTreatmentId = 'main';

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
    this.minIntervalHours = 4,
    this.color = PillColor.lime,
    this.stockCount = 28,
    this.stockPerBox = 28,
    this.stockDate,
    this.toleranceMinutes = 120,
    this.stockAlertDays = 7,
    this.prescriptionEnd,
    this.prescriptionAlertDays = 14,
    this.reminders = true,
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

  /// Planned time, minutes after local midnight.
  final int minutes;
  final int minIntervalHours;
  final PillColor color;

  /// Units in stock at [stockDate]; current stock = this minus intakes since.
  final int stockCount;
  final int stockPerBox;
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

  bool get isMain => id == mainTreatmentId;

  Treatment copyWith({
    String? startDate,
    int? minutes,
    int? intervalDays,
    int? stockCount,
    int? stockPerBox,
    String? stockDate,
    int? stockAlertDays,
    String? prescriptionEnd,
    bool clearPrescriptionEnd = false,
    int? prescriptionAlertDays,
    bool? reminders,
  }) => Treatment(
    id: id,
    name: name,
    alias: alias,
    kind: kind,
    startDate: startDate ?? this.startDate,
    activeDays: activeDays,
    pauseDays: pauseDays,
    intervalDays: intervalDays ?? this.intervalDays,
    minutes: minutes ?? this.minutes,
    minIntervalHours: minIntervalHours,
    color: color,
    stockCount: stockCount ?? this.stockCount,
    stockPerBox: stockPerBox ?? this.stockPerBox,
    stockDate: stockDate ?? this.stockDate,
    toleranceMinutes: toleranceMinutes,
    stockAlertDays: stockAlertDays ?? this.stockAlertDays,
    prescriptionEnd: clearPrescriptionEnd ? null : (prescriptionEnd ?? this.prescriptionEnd),
    prescriptionAlertDays: prescriptionAlertDays ?? this.prescriptionAlertDays,
    reminders: reminders ?? this.reminders,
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
    'minIntervalHours': minIntervalHours,
    'color': color.name,
    'stockCount': stockCount,
    'stockPerBox': stockPerBox,
    'stockDate': stockDate,
    'toleranceMinutes': toleranceMinutes,
    'stockAlertDays': stockAlertDays,
    'prescriptionEnd': prescriptionEnd,
    'prescriptionAlertDays': prescriptionAlertDays,
    'reminders': reminders,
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
    minIntervalHours: j['minIntervalHours'] as int? ?? 4,
    color: PillColor.values.byName(j['color'] as String? ?? 'lime'),
    stockCount: j['stockCount'] as int? ?? 28,
    stockPerBox: j['stockPerBox'] as int? ?? 28,
    stockDate: j['stockDate'] as String?,
    toleranceMinutes: j['toleranceMinutes'] as int? ?? 120,
    stockAlertDays: j['stockAlertDays'] as int? ?? 7,
    prescriptionEnd: j['prescriptionEnd'] as String?,
    prescriptionAlertDays: j['prescriptionAlertDays'] as int? ?? 14,
    reminders: j['reminders'] as bool? ?? true,
  );
}
