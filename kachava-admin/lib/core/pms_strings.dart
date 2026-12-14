import '../domain/pms.dart';

/// EN/ES copy of the Cloudbeds sync (Reservations, stay detail, Settings).
class PmsStrings {
  const PmsStrings(this.isEs);

  final bool isEs;

  String _t(String en, String es) => isEs ? es : en;

  // Reservations.
  String get reservations => _t('Reservations', 'Reservas');
  String toAssign(int? count) =>
      _t('To assign', 'Por asignar') + (count == null ? '' : ' ($count)');
  String get syncNow => _t('Sync with Cloudbeds', 'Sincronizar con Cloudbeds');
  String get syncing => _t('Syncing…', 'Sincronizando…');
  String get notConfigured =>
      _t('Cloudbeds is not configured', 'Cloudbeds no está configurado');
  String get syncFailed => _t(
      "Couldn't sync with Cloudbeds", 'No se pudo sincronizar con Cloudbeds');
  String get syncInfo => _t(
      'Brings new, changed and cancelled reservations from Cloudbeds. '
          'Villas are assigned here.',
      'Trae reservas nuevas, cambiadas y canceladas de Cloudbeds. '
          'Las villas se asignan aquí.');
  String summary(PmsSyncSummary s) => isEs
      ? '${s.newPending} nuevas por asignar · ${s.updated} actualizadas · '
          '${s.cancelled} canceladas · ${s.conflicts} conflictos'
      : '${s.newPending} new to assign · ${s.updated} updated · '
          '${s.cancelled} cancelled · ${s.conflicts} conflicts';

  /// "Last sync 5 min ago"; "Never synced" without a run.
  String lastSync(DateTime? at, DateTime now) {
    if (at == null) return _t('Never synced', 'Sin sincronizar');
    return _t('Last sync ', 'Última sincronización ') + ago(at, now);
  }

  String ago(DateTime at, DateTime now) {
    final minutes = now.difference(at).inMinutes;
    if (minutes < 1) return _t('just now', 'ahora');
    if (minutes < 60) return _t('$minutes min ago', 'hace $minutes min');
    final hours = minutes ~/ 60;
    if (hours < 24) return _t('$hours h ago', 'hace $hours h');
    final days = hours ~/ 24;
    return _t('$days d ago', 'hace $days d');
  }

  // Inbox.
  String get guest => _t('Guest', 'Huésped');
  String get email => _t('Email', 'Correo');
  String get phone => _t('Phone', 'Teléfono');
  String get arrival => _t('Arrival', 'Llegada');
  String get departure => _t('Departure', 'Salida');
  String get dates => _t('Dates', 'Fechas');
  String get guests => _t('Adults / children', 'Adultos / niños');

  /// Table cell: `*` marks children whose ages Cloudbeds does not send.
  String guestsValue(int adults, int children) =>
      children > 0 ? '$adults / $children*' : '$adults / 0';
  String get guestsInfo => _t(
      "* Children's ages to confirm (only under 3 are free)",
      '* Edad de los niños por confirmar (solo menores de 3 son gratis)');

  /// Panel fact: "2 / 1 child (age to confirm)".
  String guestsDetail(int adults, int children) {
    if (children == 0) return '$adults / 0';
    final kids = children == 1
        ? _t('1 child (age to confirm)', '1 niño (edad por confirmar)')
        : _t('$children children (ages to confirm)',
            '$children niños (edad por confirmar)');
    return '$adults / $kids';
  }

  String get roomType => _t('Villa type', 'Tipo de villa');
  String get source => _t('Source', 'Origen');
  String get cloudbedsStatusLabel => _t('Cloudbeds status', 'Estado Cloudbeds');
  String get noneToAssign => _t('Nothing to assign', 'Nada por asignar');
  String get assignVilla => _t('Assign villa', 'Asignar villa');
  String get assigned => _t('Villa assigned', 'Villa asignada');
  String get villaTaken =>
      _t('Villa taken on those nights', 'Villa ocupada esas noches');
  String get assignFailed => _t("Couldn't assign", 'No se pudo asignar');
  String get assignHint => _t(
      'From Cloudbeds · choose the villa to create the stay',
      'De Cloudbeds · elige la villa para crear la estancia');
  String get suggestedFromRoom => _t('Suggested from the Cloudbeds villa',
      'Sugerida por la villa de Cloudbeds');
  String get createStay => _t('Create stay', 'Crear estancia');
  String stayCreatedIn(String villa) =>
      _t('Stay created in $villa', 'Estancia creada en $villa');
  String get suggestedVilla => _t('Suggested villa', 'Villa sugerida');
  String seePending(int count) =>
      _t('See $count to assign', 'Ver $count por asignar');

  /// "KAN(1) · Ocean Villa" or just the villa type.
  String roomValue(PmsReservation r) =>
      [r.roomName, r.roomTypeName].whereType<String>().join(' · ');

  // Villa form.
  String get cloudbedsRoom =>
      _t('Cloudbeds Villa Mapping', 'Mapeo de villa en Cloudbeds');
  String get cloudbedsRoomInfo => _t(
      'Link this villa to its Cloudbeds villa to suggest it when assigning '
          'reservations.',
      'Vincula esta villa con su villa de Cloudbeds para sugerirla al '
          'asignar reservas.');
  String get noRoom => _t('None', 'Ninguna');
  String get roomsUnavailable => _t("Couldn't load Cloudbeds villas",
      'No se pudieron cargar las villas de Cloudbeds');
  String get roomTaken => _t('That Cloudbeds villa is linked to another villa',
      'Esa villa de Cloudbeds ya está vinculada a otra villa');

  String cloudbedsStatus(String raw) => switch (raw) {
        'not_confirmed' => _t('Not confirmed', 'Sin confirmar'),
        'confirmed' => _t('Confirmed', 'Confirmada'),
        'canceled' => _t('Cancelled', 'Cancelada'),
        'checked_in' => _t('Checked in', 'Registrada'),
        'checked_out' => _t('Checked out', 'Salida realizada'),
        'no_show' => _t('No show', 'No se presentó'),
        _ => raw,
      };

  // Stay detail.
  String chip(String reservationId) => 'Cloudbeds #$reservationId';
  String get datesConflict => _t(
      'Dates changed in Cloudbeds overlap another stay — review the villa',
      'Las fechas cambiadas en Cloudbeds se cruzan con otra estancia — '
          'revisa la villa');
  String get paymentsInCloudbeds =>
      _t('Managed in Cloudbeds', 'Gestionados en Cloudbeds');
  String childrenToConfirm(int n) => n == 1
      ? _t('Confirm the age of 1 child (only under 3 are free)',
          'Confirma la edad de 1 niño (solo menores de 3 son gratis)')
      : _t('Confirm the ages of $n children (only under 3 are free)',
          'Confirma la edad de $n niños (solo menores de 3 son gratis)');
  String get setInCloudbeds => _t('Set in Cloudbeds', 'Definido en Cloudbeds');

  // Settings.
  String get cloudbeds => 'Cloudbeds';
  String get autoSync => _t('Auto-sync', 'Sincronización automática');
  String get autoSyncInfo => _t(
      'Syncs reservations from Cloudbeds on this schedule.',
      'Sincroniza las reservas de Cloudbeds con esta frecuencia.');
  String get frequency => _t('Frequency', 'Frecuencia');
  String every(int minutes) => _t('Every ', 'Cada ') + interval(minutes);
  String checkInfo(int minutes) => minutes == 1440
      ? _t(
          'Automatic check runs once a day; use Sync for anything sooner.',
          'La revisión automática corre una vez al día; usa Sincronizar '
              'para algo antes.')
      : _t(
          'Automatic check runs every ${interval(minutes)}; use Sync for '
              'anything sooner.',
          'La revisión automática corre cada ${interval(minutes)}; usa '
              'Sincronizar para algo antes.');
  String interval(int minutes) =>
      minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h';
  String get lastSyncLabel => _t('Last sync', 'Última sincronización');
  String get status => _t('Status', 'Estado');
  String get lastError => _t('Last error', 'Último error');
  String get connection => _t('Connection', 'Conexión');
  String get connected => _t('Connected', 'Conectado');
  String get noApiKey => _t('No API key', 'Sin API key');
  String get apiKeyInfo => _t(
      'The API key is managed by the technical team in Secret Manager.',
      'La API key la gestiona el equipo técnico en Secret Manager.');
  String get never => _t('Never', 'Nunca');
  String syncStatus(String? raw) => switch (raw) {
        PmsSettings.statusOk => _t('OK', 'Correcto'),
        PmsSettings.statusError => _t('Error', 'Error'),
        _ => '—',
      };
  String get vpoRule => _t('VPO rule', 'Regla VPO');
  String get vpoRuleInfo => _t(
      'A Cloudbeds booking is VPO when its rate plan name or promo code is '
          'listed here.',
      'Una reserva de Cloudbeds es VPO cuando su plan de tarifa o código '
          'promocional está en esta lista.');
  String get vpoRatePlans => _t('Rate plan names', 'Planes de tarifa');
  String get vpoPromoCodes => _t('Promo codes', 'Códigos promocionales');
  String get agencyRule => _t('Marketing agencies', 'Agencias de marketing');
  String get agencyRuleInfo => _t(
      'A Cloudbeds booking comes from a marketing agency when its source is '
          'listed here.',
      'Una reserva de Cloudbeds viene de una agencia de marketing cuando su '
          'fuente está en esta lista.');
  String get agencySourceNames =>
      _t('Cloudbeds source names', 'Fuentes de Cloudbeds');
  String get onePerLine => _t('One per line', 'Uno por línea');
  String tooMany(int max) => _t('Up to $max', 'Máximo $max');
  String get saveRule => _t('Save rule', 'Guardar regla');
  String get saved => _t('Saved', 'Guardado');
  String get saveFailed => _t("Couldn't save", 'No se pudo guardar');
}
