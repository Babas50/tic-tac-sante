// Modèles de données de l'application (stockés en JSON sur le téléphone).

/// Médicament de la bibliothèque.
class Medication {
  final String id;
  String name;
  String description;
  String notes; // ex. « maximum 3 par jour »
  int colorIndex;
  int iconIndex;

  Medication({
    required this.id,
    required this.name,
    this.description = '',
    this.notes = '',
    this.colorIndex = 0,
    this.iconIndex = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'notes': notes,
        'colorIndex': colorIndex,
        'iconIndex': iconIndex,
      };

  factory Medication.fromJson(Map<String, dynamic> j) => Medication(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        colorIndex: (j['colorIndex'] ?? 0) as int,
        iconIndex: (j['iconIndex'] ?? 0) as int,
      );
}

/// daily = rappel récurrent (voir [Reminder.repeat]), once = une seule fois.
enum ReminderType { daily, once }

/// Récurrence : tous les N jours, ou certains jours de la semaine.
enum Recurrence { interval, weekdays }

/// Rappel de prise : un médicament, une heure, une quantité.
class Reminder {
  final String id;
  String medId;
  ReminderType type;
  int hour;
  int minute;

  /// Pour un rappel ponctuel : jour au format AAAA-MM-JJ.
  String? date;
  double quantity;
  String unit;
  bool active;
  DateTime createdAt;

  /// Numéro unique servant à fabriquer les identifiants de notification.
  int nid;

  /// Récurrence (rappels récurrents uniquement).
  Recurrence repeat;

  /// Tous les [intervalDays] jours (1 = tous les jours, 2 = 1 jour sur 2...).
  int intervalDays;

  /// Premier jour du cycle (AAAA-MM-JJ) pour « 1 jour sur N ».
  String? startDate;

  /// Jours de la semaine (1 = lundi ... 7 = dimanche).
  List<int> weekdays;

  /// Dernier jour du traitement (AAAA-MM-JJ, inclus), ou null si le
  /// traitement n'a pas de fin prévue. Rappels récurrents uniquement.
  String? endDate;

  /// Premier jour du traitement (AAAA-MM-JJ) s'il a commencé avant la
  /// création du rappel : sert seulement à compter sa durée. Aucune prise
  /// n'est attendue ni comptée comme oubliée avant la création du rappel.
  String? treatmentStart;

  /// Endroit où appliquer la quantité, qui s'entend alors par endroit
  /// (« 2 gouttes dans chaque œil ») : voir [sites] dans logic.dart.
  /// Vide : sans objet (comprimé, sirop...).
  String site;

  Reminder({
    required this.id,
    required this.medId,
    required this.type,
    required this.hour,
    required this.minute,
    this.date,
    required this.quantity,
    required this.unit,
    this.active = true,
    required this.createdAt,
    required this.nid,
    this.repeat = Recurrence.interval,
    this.intervalDays = 1,
    this.startDate,
    List<int>? weekdays,
    this.endDate,
    this.treatmentStart,
    this.site = '',
  }) : weekdays = weekdays ?? [];

  Map<String, dynamic> toJson() => {
        'repeat': repeat.name,
        'intervalDays': intervalDays,
        'startDate': startDate,
        'weekdays': weekdays,
        'endDate': endDate,
        'treatmentStart': treatmentStart,
        'site': site,
        'id': id,
        'medId': medId,
        'type': type.name,
        'hour': hour,
        'minute': minute,
        'date': date,
        'quantity': quantity,
        'unit': unit,
        'active': active,
        'createdAt': createdAt.toIso8601String(),
        'nid': nid,
      };

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: j['id'] as String,
        medId: j['medId'] as String,
        type: j['type'] == 'once' ? ReminderType.once : ReminderType.daily,
        hour: j['hour'] as int,
        minute: j['minute'] as int,
        date: j['date'] as String?,
        quantity: (j['quantity'] as num).toDouble(),
        unit: (j['unit'] ?? 'comprimé') as String,
        active: (j['active'] ?? true) as bool,
        createdAt: DateTime.parse(j['createdAt'] as String),
        nid: j['nid'] as int,
        // Valeurs par défaut = comportement de la version 1 (tous les jours).
        repeat: j['repeat'] == 'weekdays' ? Recurrence.weekdays : Recurrence.interval,
        intervalDays: ((j['intervalDays'] ?? 1) as int).clamp(1, 365),
        startDate: j['startDate'] as String?,
        weekdays: ((j['weekdays'] ?? []) as List).map((e) => e as int).toList(),
        endDate: j['endDate'] as String?,
        treatmentStart: j['treatmentStart'] as String?,
        site: (j['site'] ?? '') as String,
      );
}

/// Préfixe des prises ponctuelles saisies hors rappel.
const manualPrefix = 'manual-';

enum HistoryStatus { pris, decale, oublie }

/// Ligne d'historique : prise, décalage ou oubli d'une occurrence de rappel.
class HistoryEntry {
  final String id;
  final String reminderId;
  final String medId;
  final String medName;
  final double quantity;
  final String unit;

  /// Endroit d'application (voir [Reminder.site]).
  final String site;

  /// Jour de l'occurrence (AAAA-MM-JJ).
  final String date;
  final DateTime planned;

  /// Heure réelle de la prise ou du décalage.
  final DateTime? actual;
  final HistoryStatus status;
  final bool once;

  /// Pour un décalage : nouvelle heure de rappel.
  final DateTime? until;

  HistoryEntry({
    required this.id,
    required this.reminderId,
    required this.medId,
    required this.medName,
    required this.quantity,
    required this.unit,
    this.site = '',
    required this.date,
    required this.planned,
    this.actual,
    required this.status,
    this.once = false,
    this.until,
  });

  String get key => occurrenceKey(reminderId, date);

  /// Prise ponctuelle saisie à la main, hors rappel programmé.
  bool get manual => reminderId.startsWith(manualPrefix);

  HistoryEntry copyWith({
    double? quantity,
    String? unit,
    String? date,
    DateTime? planned,
    DateTime? actual,
    HistoryStatus? status,
    String? medId,
    String? medName,
  }) =>
      HistoryEntry(
        id: id,
        reminderId: reminderId,
        medId: medId ?? this.medId,
        medName: medName ?? this.medName,
        quantity: quantity ?? this.quantity,
        unit: unit ?? this.unit,
        site: site,
        date: date ?? this.date,
        planned: planned ?? this.planned,
        actual: actual ?? this.actual,
        status: status ?? this.status,
        once: once,
        until: until,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'reminderId': reminderId,
        'medId': medId,
        'medName': medName,
        'quantity': quantity,
        'unit': unit,
        'site': site,
        'date': date,
        'planned': planned.toIso8601String(),
        'actual': actual?.toIso8601String(),
        'status': status.name,
        'once': once,
        'until': until?.toIso8601String(),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        reminderId: j['reminderId'] as String,
        medId: (j['medId'] ?? '') as String,
        medName: (j['medName'] ?? '') as String,
        quantity: ((j['quantity'] ?? 1) as num).toDouble(),
        unit: (j['unit'] ?? '') as String,
        site: (j['site'] ?? '') as String,
        date: j['date'] as String,
        planned: DateTime.parse(j['planned'] as String),
        actual: j['actual'] == null ? null : DateTime.parse(j['actual'] as String),
        status: HistoryStatus.values.firstWhere((s) => s.name == j['status'],
            orElse: () => HistoryStatus.pris),
        once: (j['once'] ?? false) as bool,
        until: j['until'] == null ? null : DateTime.parse(j['until'] as String),
      );
}

String occurrenceKey(String reminderId, String date) => '$reminderId|$date';

/// Profil affiché en en-tête du PDF pour le médecin, et coordonnées du
/// médecin pour lui envoyer ce PDF par e-mail.
class Profile {
  String name;
  DateTime? birthDate;
  String doctorName;
  String doctorEmail;
  Profile({this.name = '', this.birthDate, this.doctorName = '', this.doctorEmail = ''});

  Map<String, dynamic> toJson() => {
        'name': name,
        'birthDate': birthDate?.toIso8601String(),
        'doctorName': doctorName,
        'doctorEmail': doctorEmail,
      };

  factory Profile.fromJson(Map<String, dynamic>? j) => j == null
      ? Profile()
      : Profile(
          name: (j['name'] ?? '') as String,
          birthDate: j['birthDate'] == null
              ? null
              : DateTime.parse(j['birthDate'] as String),
          doctorName: (j['doctorName'] ?? '') as String,
          doctorEmail: (j['doctorEmail'] ?? '') as String,
        );
}

/// Motif de vibration des rappels.
enum VibrationStyle { courte, normale, insistante }

extension VibrationStyleInfo on VibrationStyle {
  String get label => switch (this) {
        VibrationStyle.courte => 'Courte',
        VibrationStyle.normale => 'Normale',
        VibrationStyle.insistante => 'Insistante',
      };

  /// Motif Android : pause, vibration, pause, vibration... (millisecondes).
  List<int> get pattern => switch (this) {
        VibrationStyle.courte => const [0, 300],
        VibrationStyle.normale => const [0, 500, 250, 500],
        VibrationStyle.insistante => const [0, 900, 400, 900, 400, 900, 400, 900],
      };
}

/// Son et vibration des rappels. [soundUri] vide : son par défaut du
/// téléphone. Le son et la vibration sont indépendants.
class AlertSettings {
  final bool sound;
  final String soundUri;
  final String soundTitle;
  final bool vibrate;
  final VibrationStyle vibration;

  const AlertSettings({
    this.sound = true,
    this.soundUri = '',
    this.soundTitle = '',
    this.vibrate = true,
    this.vibration = VibrationStyle.normale,
  });

  AlertSettings copyWith({
    bool? sound,
    String? soundUri,
    String? soundTitle,
    bool? vibrate,
    VibrationStyle? vibration,
  }) =>
      AlertSettings(
        sound: sound ?? this.sound,
        soundUri: soundUri ?? this.soundUri,
        soundTitle: soundTitle ?? this.soundTitle,
        vibrate: vibrate ?? this.vibrate,
        vibration: vibration ?? this.vibration,
      );

  /// Nom affiché de la sonnerie.
  String get soundLabel => !sound
      ? 'Aucun son'
      : soundUri.isEmpty
          ? 'Son de notification du téléphone'
          : (soundTitle.isEmpty ? 'Sonnerie choisie' : soundTitle);

  Map<String, dynamic> toJson() => {
        'sound': sound,
        'soundUri': soundUri,
        'soundTitle': soundTitle,
        'vibrate': vibrate,
        'vibration': vibration.name,
      };

  factory AlertSettings.fromJson(Map<String, dynamic>? j) => j == null
      ? const AlertSettings()
      : AlertSettings(
          sound: (j['sound'] ?? true) as bool,
          soundUri: (j['soundUri'] ?? '') as String,
          soundTitle: (j['soundTitle'] ?? '') as String,
          vibrate: (j['vibrate'] ?? true) as bool,
          vibration: VibrationStyle.values.firstWhere((v) => v.name == j['vibration'],
              orElse: () => VibrationStyle.normale),
        );

  @override
  bool operator ==(Object other) =>
      other is AlertSettings &&
      other.sound == sound &&
      other.soundUri == soundUri &&
      other.vibrate == vibrate &&
      other.vibration == vibration;

  @override
  int get hashCode => Object.hash(sound, soundUri, vibrate, vibration);
}

/// Toutes les données hors historique.
/// Position du bouton flottant « Prise en plus », choisie par un appui long
/// puis un glisser. Indépendante de la taille de l'écran : collé au bord
/// gauche ou droit, et hauteur en fraction de l'espace libre (0 = tout en
/// haut, 1 = tout en bas). Survit ainsi à la rotation et aux changements de
/// taille de police.
class FabPosition {
  final bool left;
  final double y;

  const FabPosition({this.left = false, this.y = 1});

  /// Position d'origine : en bas à droite.
  static const standard = FabPosition();

  bool get isStandard => !left && y >= 1;

  Map<String, dynamic> toJson() => {'side': left ? 'left' : 'right', 'y': y};

  factory FabPosition.fromJson(Map<String, dynamic>? j) {
    if (j == null) return standard;
    final raw = j['y'];
    final y = raw is num && raw.isFinite ? raw.toDouble().clamp(0.0, 1.0) : 1.0;
    return FabPosition(left: j['side'] == 'left', y: y);
  }

  @override
  bool operator ==(Object other) => other is FabPosition && other.left == left && other.y == y;

  @override
  int get hashCode => Object.hash(left, y);
}

class AppData {
  List<Medication> meds;
  List<Reminder> reminders;
  Profile profile;
  AlertSettings alerts;
  FabPosition fabPosition;
  bool onboardingDone;
  int nextNid;

  AppData({
    List<Medication>? meds,
    List<Reminder>? reminders,
    Profile? profile,
    this.alerts = const AlertSettings(),
    this.fabPosition = FabPosition.standard,
    this.onboardingDone = false,
    this.nextNid = 1,
  })  : meds = meds ?? [],
        reminders = reminders ?? [],
        profile = profile ?? Profile();

  Medication? med(String id) {
    for (final m in meds) {
      if (m.id == id) return m;
    }
    return null;
  }

  Reminder? reminder(String id) {
    for (final r in reminders) {
      if (r.id == id) return r;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'meds': meds.map((m) => m.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'profile': profile.toJson(),
        'alerts': alerts.toJson(),
        'fabPosition': fabPosition.toJson(),
        'onboardingDone': onboardingDone,
        'nextNid': nextNid,
      };

  factory AppData.fromJson(Map<String, dynamic> j) => AppData(
        meds: ((j['meds'] ?? []) as List)
            .map((e) => Medication.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        reminders: ((j['reminders'] ?? []) as List)
            .map((e) => Reminder.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        profile: Profile.fromJson(j['profile'] == null
            ? null
            : Map<String, dynamic>.from(j['profile'])),
        alerts: AlertSettings.fromJson(
            j['alerts'] == null ? null : Map<String, dynamic>.from(j['alerts'])),
        fabPosition: FabPosition.fromJson(j['fabPosition'] is Map
            ? Map<String, dynamic>.from(j['fabPosition'])
            : null),
        onboardingDone: (j['onboardingDone'] ?? false) as bool,
        nextNid: (j['nextNid'] ?? 1) as int,
      );
}
