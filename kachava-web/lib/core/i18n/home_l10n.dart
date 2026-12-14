import 'l10n.dart';

/// Home strings (EN/ES): hero, stay dates, villa check-in / check-out, villa
/// summary, quick actions, featured and the Resort Host contact footer.
/// Resort content (titles, rules, slides, contacts) comes from the API.
extension HomeL10n on L10n {
  String _h(String en, String esText) => es ? esText : en;

  String get welcomeFallback => _h('Welcome', 'Bienvenido');

  /// Over the reservation photo once nothing is pending in the journey.
  String get allSetHero => _h('All set · Your private villa awaits',
      'Todo listo · Tu villa privada te espera');

  // Stay dates
  String get checkInLabel => _h('Check-In', 'Llegada');
  String get checkOutLabel => _h('Check-Out', 'Salida');

  /// "Nov 03 · Tuesday" / "03 nov · martes".
  String longDate(DateTime day) {
    final dd = day.day.toString().padLeft(2, '0');
    final weekday = (es ? _weekdaysEs : _weekdaysEn)[day.weekday - 1];
    final month = date(day).replaceAll(RegExp(r'[0-9 ]'), '');
    return es ? '$dd $month · $weekday' : '$month $dd · $weekday';
  }

  static const _weekdaysEn = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    'Sunday', //
  ];
  static const _weekdaysEs = [
    'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado',
    'domingo', //
  ];

  /// Resort `HH:mm` as "3:00 PM" (EN) or "15:00" (ES).
  String stayTime(String hhmm) {
    final parts = hhmm.split(':');
    final hour = int.tryParse(parts.first);
    if (es || hour == null || parts.length < 2) return hhmm;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$h12:${parts[1]} ${hour < 12 ? 'AM' : 'PM'}';
  }

  // Check-in / check-out
  String get expediteCheckIn =>
      _h('Expedite Villa Check-In', 'Agiliza tu check-in de Villa');
  String get checkInComplete =>
      _h('Villa Check-In Complete ✓', 'Check-in de Villa completo ✓');
  String get villaPreparing => _h('Villa preparing', 'Villa en preparación');
  String get checkOutAction => _h('Check-Out', 'Check-out');
  String get checkOutConfirm =>
      _h('Request express check-out?', '¿Solicitar check-out exprés?');
  String get checkOutConfirmInfo => _h(
      'Your Resort Host reviews your folio and closes your stay.',
      'Tu Resort Host revisa tu cuenta y cierra tu estancia.');
  String get request => _h('Request', 'Solicitar');
  String get checkOutRequested =>
      _h('Check-out requested ✓', 'Check-out solicitado ✓');

  // Villa summary
  String get vpoPackage => _h('VPO Package', 'Paquete VPO');

  // Included services (ADR-015)
  String get yourPackage => _h('Your package', 'Tu paquete');
  String get includedInYourStay =>
      _h('Included in your stay', 'Incluido en tu estancia');
  String get toSchedule => _h('To schedule', 'Por agendar');
  String get scheduled => _h('Scheduled', 'Agendado');
  String get enjoyed => _h('Enjoyed', 'Disfrutado');

  /// "2 of 5 left" / "Quedan 2 de 5".
  String unitsLeft(int left, int total) =>
      _h('$left of $total left', 'Quedan $left de $total');

  /// Alternatives of a choice: "A or B" / "A o B".
  String eitherOf(List<String> names) => names.join(_h(' or ', ' o '));
  String get chooseOne => _h('choose one', 'elige una');
  String nightsCount(int n) =>
      n == 1 ? _h('1 night', '1 noche') : _h('$n nights', '$n noches');
  String adultsCount(int n) =>
      n == 1 ? _h('1 adult', '1 adulto') : _h('$n adults', '$n adultos');
  String childrenUnder3(int n) => n == 1
      ? _h('1 child under 3', '1 menor de 3')
      : _h('$n children under 3', '$n menores de 3');
  String get reservationId => _h('Reservation ID', 'N.º de reserva');

  // Quick actions
  String get signWaiver => _h('Sign Release Waiver', 'Firmar exención');
  String get signed => _h('✓ Signed', '✓ Firmada');
  String get addOns =>
      _h('Add-ons & Curated Upgrades', 'Extras y mejoras seleccionadas');
  String get connectWifi =>
      _h('Connect to Villa Wi-Fi', 'Conéctate al Wi-Fi de la Villa');
  String get tapToCopy =>
      _h('Tap to copy the password', 'Toca para copiar la clave');
  String get mapDirections => _h('Map & Directions', 'Mapa y cómo llegar');
  String get openMap => _h('Open map', 'Abrir mapa');
  String get directory =>
      _h('Villa & Guest Directory', 'Directorio de Villa y huésped');
  String get checkInInstructions =>
      _h('Check-In Instructions', 'Instrucciones de check-in');
  String get villaInformation =>
      _h('Villa Information', 'Información de tu Villa');
  String get houseRules =>
      _h('House Rules & Policies', 'Reglas y políticas de la casa');

  // Featured & contact
  String get featured => _h('Featured', 'Destacados');
  String get contactHost =>
      _h('Contact Your Resort Host', 'Contacta a tu Resort Host');
  String get messageHost =>
      _h('Message Resort Host', 'Escribir al Resort Host');
  String get sendText => _h('Send a text', 'Enviar SMS');
  String get sendEmail => _h('Send an Email', 'Enviar un correo');

  // Check-in sheet
  String get villaCheckIn => _h('Villa Check-In', 'Check-in de Villa');
  String get yourStay => _h('Your stay', 'Tu estancia');
  String get confirmDetails =>
      _h('I confirm my stay details', 'Confirmo los datos de mi estancia');
  String get partyGuests => _h('Guests', 'Huéspedes');
  String get partyGuestsInfo => _h(
      'Everyone on the reservation, as on their passport: every guest is '
          'required. Only your Resort Host can see them.',
      'Todos los de la reservación, como en su pasaporte: cada huésped es '
          'obligatorio. Solo los ve tu Resort Host.');
  String partyGuestTitle(int number, {required bool lead}) => lead
      ? _h('Guest $number · You', 'Huésped $number · Tú')
      : _h('Guest $number', 'Huésped $number');
  String get passportFullName => _h(
      'Full name (as on passport)', 'Nombre completo (como en el pasaporte)');
  String get nationality => _h('Nationality', 'Nacionalidad');
  String get dateOfBirth => _h('Date of birth', 'Fecha de nacimiento');
  String get passportNumber => _h('Passport number', 'Número de pasaporte');
  String get addPassportPhoto =>
      _h('Add passport photo', 'Agregar foto del pasaporte');
  String get passportPhotoAdded =>
      _h('Passport photo added ✓', 'Foto del pasaporte agregada ✓');
  String get releaseWaiver =>
      _h('Release waiver', 'Exención de responsabilidad');
  String get fullNameSignature =>
      _h('Full name (signature)', 'Nombre completo (firma)');
  String get completeCheckIn => _h('Complete check-in', 'Completar check-in');
  String get checkInDone =>
      _h('Villa check-in complete', 'Check-in de Villa completo');
  String get sign => _h('Sign', 'Firmar');
  String get waiverSigned => _h('Waiver signed', 'Exención firmada');
  String get checkOutSent => _h('Check-out requested', 'Check-out solicitado');
}
