import '../domain/stay_package.dart';

/// EN/ES copy of the reservation source (ADR-015): reservations, stay
/// detail, the service editor and the Source inclusions matrix.
class ReservationSourceStrings {
  const ReservationSourceStrings(this.isEs);

  final bool isEs;

  String _t(String en, String es) => isEs ? es : en;

  String get source => _t('Reservation source', 'Origen de la reserva');
  String get sourceShort => _t('Source', 'Origen');
  String get info => _t(
      'Decides what the stay includes. VPO: the direct package · Direct: '
          'website, phone or email at the Standard rate · OTA: Airbnb, '
          'Booking.com, Expedia… · Agency: a marketing agency.',
      'Define lo que incluye la estancia. VPO: el paquete directo · '
          'Directo: sitio web, teléfono o correo a tarifa estándar · OTA: '
          'Airbnb, Booking.com, Expedia… · Agencia: una agencia de marketing.');

  String label(ReservationSource s) => switch (s) {
        ReservationSource.ota => 'OTA',
        ReservationSource.marketingAgency =>
          _t('Marketing agency', 'Agencia de marketing'),
        ReservationSource.directStandard =>
          _t('Direct · Standard rate', 'Directo · Tarifa estándar'),
        ReservationSource.directVpo =>
          _t('Direct · VPO package', 'Directo · Paquete VPO'),
      };

  /// Matrix column headers.
  String column(ReservationSource s) => switch (s) {
        ReservationSource.ota => 'OTA',
        ReservationSource.marketingAgency => _t('Agency', 'Agencia'),
        ReservationSource.directStandard => _t('Direct', 'Directo'),
        ReservationSource.directVpo => 'VPO',
      };

  String channel(OtaChannel c) => switch (c) {
        OtaChannel.airbnb => 'Airbnb',
        OtaChannel.bookingCom => 'Booking.com',
        OtaChannel.expedia => 'Expedia',
        OtaChannel.otherOta => _t('Other OTA', 'Otra OTA'),
      };

  String get otaChannel => 'OTA';
  String get agencyName => _t('Agency', 'Agencia');

  /// "OTA · Airbnb", "Marketing agency · Lux Travel", "Direct · VPO package".
  String describe(StaySource s) {
    final detail = switch (s.source) {
      ReservationSource.ota =>
        s.otaChannel == null ? null : channel(s.otaChannel!),
      ReservationSource.marketingAgency => s.agencyName,
      _ => null,
    };
    return detail == null || detail.isEmpty
        ? label(s.source)
        : '${label(s.source)} · $detail';
  }

  String get needsReview => _t('Review source', 'Revisar origen');
  String get confirm => _t('Confirm', 'Confirmar');
  String get needsReviewInfo => _t(
      'Cloudbeds did not say where this booking came from. Confirm the '
          'source so the stay gets the right inclusions.',
      'Cloudbeds no indicó de dónde viene esta reserva. Confirma el origen '
          'para que la estancia reciba lo que le corresponde.');

  String includedFor(ReservationSource s) =>
      _t('Included for ${label(s)}', 'Incluido para ${label(s)}');

  // Source inclusions matrix (Settings).
  String get matrix => _t('Source inclusions', 'Inclusiones por origen');
  String get matrixInfo => _t(
      'How many times each source includes a service (0 = extra charge). '
          'Per-night and choice options are edited in the service.',
      'Cuántas veces incluye cada origen un servicio (0 = con cargo). Por '
          'noche y las opciones de elección se editan en el servicio.');
  String get service => _t('Service', 'Servicio');
  String get perNightShort => _t('/ night', '/ noche');
  String get choice => _t('choice', 'a elegir');
  String get saved => _t('Saved', 'Guardado');
  String get noServices => _t('No services yet', 'Aún no hay servicios');

  // Per-stay inclusions.
  String get stayInclusions =>
      _t('Included in this stay', 'Incluido en esta estancia');
  String get stayInclusionsInfo => _t(
      'A snapshot of the source when the stay was created. Change a quantity '
          'for this stay only; what was used is kept.',
      'Copia de lo que daba el origen al crear la estancia. Cambia una '
          'cantidad solo para esta estancia; lo usado se conserva.');
  String usage(int used, int included) =>
      _t('$used of $included used', '$used de $included usados');
  String get nothingIncluded => _t(
      'Nothing included beyond the villa', 'Nada incluido además de la villa');
}
