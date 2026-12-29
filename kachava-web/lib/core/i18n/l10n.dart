import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/guest_extras.dart';
import '../../domain/requests.dart';

enum Lang { en, es }

/// Every visible portal string, EN/ES. Labels are 1-3 words; explanations
/// live in tooltips. Catalog content comes from the admin, never from here.
class L10n {
  const L10n(this.lang);

  final Lang lang;
  bool get es => lang == Lang.es;
  String _t(String en, String esText) => es ? esText : en;

  /// Admin text in the current language; a missing Spanish text is never
  /// auto-translated.
  String text(LocalizedText value) {
    if (value.isEmpty) return '';
    if (!es) return value.en.isNotEmpty ? value.en : value.es;
    return value.es.isNotEmpty ? value.es : translationPending;
  }

  String get translationPending =>
      _t('Translation pending', 'Traducción pendiente');

  // Tabs & titles
  String get tabHome => _t('Home', 'Inicio');
  String get tabServices => _t('Services', 'Servicios');
  String get tabRequests => _t('Requests', 'Solicitudes');
  String get tabHost => _t('Host', 'Host');
  String get myRequests => _t('My requests', 'Mis solicitudes');
  String get resortHost => 'Resort Host';

  /// "Available 9:00 AM – 6:00 PM" (resort time).
  String hostAvailable(String start, String end) => _t(
      'Available ${time(start)} – ${time(end)}',
      'Disponible ${time(start)} – ${time(end)}');
  String get urgentCall => _t('Urgent? Call', '¿Urgente? Llama');
  String get languageToggle => _t('Language', 'Idioma');
  String get includedInPackage =>
      _t('Included in your package ✓', 'Incluido en tu paquete ✓');
  String get includedInStay =>
      _t('Included in your stay ✓', 'Incluido en tu estancia ✓');
  String get villaHeroAlt =>
      _t('Kachava Lux villa facade', 'Fachada de una villa Kachava Lux');

  // Access & loading
  String get accessTitle => _t('Guest access', 'Acceso de huésped');
  String get linkMissing => _t('Open the link from your Resort Host.',
      'Abre el enlace de tu Resort Host.');
  String get linkInvalid => _t('This link is not valid. Ask your Resort Host.',
      'Este enlace no es válido. Pide uno a tu Resort Host.');
  String get linkExpired => _t(
      'Your link has expired. Ask your Resort Host for a new one.',
      'Tu enlace expiró, pide uno nuevo a tu Resort Host.');
  String get loading => _t('Loading', 'Cargando');
  String get reconnecting => _t('Reconnecting…', 'Reconectando…');
  String get refresh => _t('Refresh', 'Actualizar');
  String get retry => _t('Retry', 'Reintentar');
  String get loadFailed => _t("Couldn't load", 'No se pudo cargar');
  String get installAppHint =>
      _t('Add Kachava to your phone', 'Agrega Kachava a tu teléfono');
  String get installAppAction => _t('Install app', 'Instalar app');
  String get installIosHow => _t('How', 'Cómo');
  String get installIosTitle => _t('Add Kachava to your Home Screen',
      'Agrega Kachava a tu pantalla de inicio');
  List<String> get installIosSteps => [
        _t('In Safari, tap ••• at the bottom of the screen (or the Share icon).',
            'En Safari, toca ••• en la parte inferior (o el ícono Compartir).'),
        _t('Tap Share, then "Add to Home Screen" (under "View More" if you don\'t see it).',
            'Toca Compartir y luego "Agregar a inicio" (en "Ver más" si no aparece).'),
        _t('Keep "Open as Web App" on and tap Add. Kachava opens from your Home Screen.',
            'Deja activado "Abrir como app web" y toca Agregar. Kachava se abre desde tu pantalla de inicio.'),
      ];
  String get dismiss => _t('Dismiss', 'Cerrar');

  // Home
  String get wifi => 'Wi-Fi';
  String get copyFailed => _t("Couldn't copy", 'No se pudo copiar');
  String stepTitle(int step) => switch (step) {
        1 => _t('Before arrival', 'Antes de llegar'),
        2 => _t('During stay', 'Durante tu estancia'),
        _ => _t('Departure', 'Tu salida'),
      };
  String progress(int done, int total) =>
      _t('$done of $total', '$done de $total');
  String next(String name) => _t('Next: $name', 'Siguiente: $name');
  String get notNow => _t('Not now', 'Ahora no');
  String get skipped => _t('Skipped', 'Omitida');
  String get draft => _t('Draft', 'Borrador');
  String get pending => _t('Pending', 'Pendiente');
  String get done => _t('Done', 'Lista');
  String seeAll(int n) => _t('See all $n', 'Ver todas ($n)');
  String get showLess => _t('Show less', 'Ver menos');
  String stepSemantics(int step, int done, int total, bool expanded) => _t(
      'Step $step of 3, ${stepTitle(step)}, $done of $total done, ${expanded ? 'expanded' : 'collapsed'}',
      'Paso $step de 3, ${stepTitle(step)}, $done de $total listas, ${expanded ? 'abierto' : 'cerrado'}');
  String get ownTransport => _t('Own transport', 'Transporte propio');
  String get arrangeOwn => _t('I arrange my own', 'Lo organizo yo');

  // Core tasks
  String get taskFlight => _t('Flight & transfer', 'Vuelo y traslado');
  String get taskPreferences => _t('Preferences', 'Preferencias');
  String get taskDeparture => _t('Departure transfer', 'Traslado de salida');
  String get taskRating => _t('Rate your stay', 'Califica tu estancia');

  String section(String key) => switch (key) {
        'IN_VILLA' => _t('In villa', 'En la villa'),
        'DINING' => _t('Dining', 'Gastronomía'),
        'EXPERIENCES' => _t('Experiences', 'Experiencias'),
        'WELLNESS' => _t('Wellness', 'Bienestar'),
        'TRANSPORTATION' => _t('Transport', 'Transporte'),
        _ => key,
      };

  // Services
  String get search => _t('Search', 'Buscar');
  String get all => _t('All', 'Todo');
  String get when => _t('When', 'Cuándo');
  String get whenAny => _t('Any', 'Cualquiera');
  String get whenBefore => _t('Before', 'Antes');
  String get whenDuring => _t('During', 'Durante');
  String servicesCount(int n) => _t('$n services', '$n servicios');
  String get noResults => _t('No results', 'Sin resultados');
  String get clear => _t('Clear', 'Limpiar');
  String get nothingYet => _t('Nothing yet', 'Nada aún');
  String get askHost => _t('Ask Host', 'Preguntar al Host');
  String showMore(int n) => _t('Show $n more', 'Ver $n más');
  String get more => _t('More', 'Más');
  String get close => _t('Close', 'Cerrar');
  String get includes => _t('Includes', 'Incluye');
  String get bring => _t('Bring', 'Llevar');
  String get meetingPoint => _t('Meeting point', 'Punto de encuentro');
  String get rules => _t('Rules', 'Reglas');
  String get actionOrder => _t('Order', 'Pedir');
  String get actionBook => _t('Book', 'Reservar');
  String get actionRequest => _t('Request', 'Solicitar');
  String get actionChoose => _t('Choose', 'Elegir');
  String get actionPlanTrip => _t('Plan trip', 'Planear viaje');
  String get unavailable => _t('Not available', 'No disponible');
  String get noItems => _t('No options yet', 'Sin opciones aún');
  String photoOf(int i, int n) => '$i/$n';

  /// "\$120 USD / person", "\$40–75 USD", "Included ✓", "On request":
  /// every amount in USD, then its unit.
  String price(ServicePricing p, (double, double)? range) {
    if (p.mode == PricingMode.included) return _t('Included ✓', 'Incluido ✓');
    if (p.mode == PricingMode.onRequest) return onRequest;
    final base = p.amount != null
        ? _amount(p.amount!)
        : range == null
            ? null
            : range.$1 == range.$2
                ? _amount(range.$1)
                : '${_amount(range.$1)}–${_amount(range.$2).substring(1)}';
    if (base == null) return onRequest;
    return switch (p.mode) {
      PricingMode.perPerson => _t('$base USD / person', '$base USD / persona'),
      PricingMode.perUnit => _t('$base USD / item', '$base USD / unidad'),
      PricingMode.perHour => _t('$base USD / hour', '$base USD / hora'),
      _ => '$base USD',
    };
  }

  String get onRequest => _t('On request', 'A consultar');

  /// A vehicle's price and what it covers: "\$95 USD / vehicle".
  String vehiclePrice(double usd, TransportPriceBasis? basis) =>
      switch (basis) {
        TransportPriceBasis.perVehicle =>
          _t('${money(usd)} / vehicle', '${money(usd)} / vehículo'),
        TransportPriceBasis.perTrip =>
          _t('${money(usd)} / trip', '${money(usd)} / viaje'),
        null => money(usd),
      };

  /// "\$120", "\$12.50" (whole dollars without cents).
  static String _amount(double v) =>
      '\$${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';

  String money(double v) =>
      '\$${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)} USD';

  String leadTime(int? hours) {
    if (hours == null || hours <= 0) return '';
    return _t('$hours h ahead', '$hours h antes');
  }

  // Forms
  String stepOf(int page, int pages) =>
      _t('Step $page of $pages', 'Paso $page de $pages');
  String get nextPage => _t('Next', 'Siguiente');
  String get back => _t('Back', 'Atrás');
  String get review => _t('Review', 'Revisar');
  String get edit => _t('Edit', 'Editar');
  String get saveExit => _t('Save & exit', 'Guardar y salir');
  String get sending => _t('Sending…', 'Enviando…');
  String get send => _t('Send', 'Enviar');
  String get save => _t('Save', 'Guardar');
  String get dateLabel => _t('Date', 'Fecha');
  String get timeLabel => _t('Time', 'Hora');
  String get people => _t('People', 'Personas');

  /// An item category written "English | Español" in the catalog, in the
  /// current language (a single-language category is shown as is).
  String categoryText(String raw) {
    final parts = raw.split(' | ');
    if (parts.length != 2) return raw;
    return (es ? parts[1] : parts[0]).trim();
  }

  String get yes => _t('Yes', 'Sí');
  String get celebrationQuestion =>
      _t('Celebrating something?', '¿Celebran algo?');
  String celebrationType(CelebrationType t) => switch (t) {
        CelebrationType.none => _t('Nothing this time', 'Nada esta vez'),
        CelebrationType.birthday => _t('Birthday', 'Cumpleaños'),
        CelebrationType.anniversary => _t('Anniversary', 'Aniversario'),
        CelebrationType.honeymoon => _t('Honeymoon', 'Luna de miel'),
        CelebrationType.proposal => _t('Proposal', 'Propuesta'),
        CelebrationType.other => _t('Other', 'Otro'),
      };
  String get celebrationFor => _t('For whom', 'Para quién');
  String get petsQuestion => _t('Traveling with pets?', '¿Viajas con mascota?');
  String petNumber(int n) => _t('Pet $n', 'Mascota $n');
  String petSpecies(PetSpecies s) => switch (s) {
        PetSpecies.dog => _t('Dog', 'Perro'),
        PetSpecies.cat => _t('Cat', 'Gato'),
        PetSpecies.other => _t('Other', 'Otro'),
      };
  String get petName => _t('Name', 'Nombre');
  String get remove => _t('Remove', 'Quitar');
  String get petWeight => _t('Weight (lb)', 'Peso (lb)');
  String get addPet => _t('Add pet', 'Agregar mascota');
  String dishesChosen(int n, int max) =>
      _t('$n of $max dishes', '$n de $max platillos');
  String get chooseDish =>
      _t('Choose at least one dish', 'Elige al menos un platillo');
  String get fullyBooked => _t('Fully booked', 'Completo');
  String get dateToConfirm => _t('Date to be confirmed', 'Fecha por confirmar');
  String get childSeatsQuestion =>
      _t('Child seats?', '¿Asientos para menores?');
  String get childSeats => _t('Child seats', 'Asientos para menores');
  String childSeatCount(int n) => n == 1
      ? _t('1 child seat', '1 asiento para menor')
      : _t('$n child seats', '$n asientos para menores');
  String petPolicy(int max, double lbs) => _t(
      'Up to $max pets · ${_lbs(lbs)} lb combined',
      'Hasta $max mascotas · ${_lbs(lbs)} lb en total');
  String petsOverLimit(double lbs) =>
      _t('Over ${_lbs(lbs)} lb combined', 'Más de ${_lbs(lbs)} lb en total');
  static String _lbs(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  String get petsInfo => _t('House pet rules apply; your Resort Host confirms.',
      'Aplican las reglas de mascotas; tu Resort Host confirma.');
  String get no => _t('No', 'No');
  String get bookingDetails => _t('Details', 'Detalles');
  String guestNumber(int n, int of) =>
      _t('Guest $n of $of', 'Huésped $n de $of');
  String get notes => _t('Notes', 'Notas');
  String get diet => _t('Diet', 'Dieta');
  String get allergies => _t('Allergies', 'Alergias');
  String get none => _t('None', 'Ninguna');
  String get health => _t('Health', 'Salud');
  String get pickDate => _t('Pick date', 'Elegir fecha');
  String get ageConfirm => _t('I am 18 or older', 'Tengo 18 años o más');
  String itemsSelected(int n) =>
      _t('$n items selected', '$n artículos seleccionados');
  String itemsTotal(int count, String total) =>
      _t('$count items · $total', '$count artículos · $total');
  String mixersNote(int perBottle) => _t(
      'Each bottle includes $perBottle mixers of your choice, at no extra cost.',
      'Cada botella incluye $perBottle mezcladores de tu elección, sin costo adicional.');
  String mixersSelected(int n, int of) =>
      _t('$n of $of selected', '$n de $of seleccionados');
  String bottlesAndMixers(int bottles, int mixers, String total) => _t(
      '$bottles ${bottles == 1 ? 'bottle' : 'bottles'} · '
          '$mixers ${mixers == 1 ? 'mixer' : 'mixers'} included · $total',
      '$bottles ${bottles == 1 ? 'botella' : 'botellas'} · '
          '$mixers ${mixers == 1 ? 'mezclador incluido' : 'mezcladores incluidos'} · $total');
  String get termsTitle => _t('Terms & conditions', 'Términos y condiciones');
  String get substitutions => _t('Substitutions', 'Sustituciones');
  String get substitutionsYes => _t('Yes, I authorize comparable substitutions',
      'Sí, autorizo sustitutos comparables');
  String get substitutionsNo => _t(
      'No, please do not substitute unavailable items',
      'No, por favor no sustituir artículos no disponibles');
  String get acceptTerms => _t(
      'I accept the terms & conditions', 'Acepto los términos y condiciones');
  String substitutionsChoice(bool allowed) => allowed
      ? _t('Substitutions: allowed', 'Sustituciones: permitidas')
      : _t('Substitutions: not allowed', 'Sustituciones: no permitidas');
  String get searchItems => _t('Search products', 'Buscar productos');
  String get portions => _t('Portions', 'Porciones');
  String get ozPerPortion => _t('Oz per portion', 'Oz por porción');
  String ozOption(int oz) => '$oz oz';
  String get estimateNote => _t('Estimated — final cut weight may vary',
      'Estimado — el peso final del corte puede variar');

  /// "$3.31 / oz": per-oz price shown to cents.
  String perOz(double usd) => '\$${usd.toStringAsFixed(2)} / oz';

  /// "Estimated total · 5 × 12 oz = 60 oz · $198.68".
  String estimate(int portions, int oz, double total) {
    final cents = ((total * 100).roundToDouble() / 100).toStringAsFixed(2);
    final math = '$portions × $oz oz = ${portions * oz} oz · \$$cents';
    return _t('Estimated total · $math', 'Total estimado · $math');
  }

  /// "2 × Water"; by-weight lines read "5 × 12 oz Steak".
  String orderLine(int quantity, String name, {int? oz}) =>
      oz == null ? '$quantity × $name' : '$quantity × $oz oz $name';
  String changeUntil(String when) =>
      _t('Change until $when', 'Cambia hasta $when');
  String get airport => _t('Airport', 'Aeropuerto');
  String get airline => _t('Airline', 'Aerolínea');
  String get flightNo => _t('Flight no.', 'N.º de vuelo');
  String get terminalOpt => _t('Terminal (optional)', 'Terminal (opcional)');
  String get from => _t('From', 'Desde');
  String get to => _t('To', 'Hasta');
  String get passengers => _t('Passengers', 'Pasajeros');
  String get bags => _t('Bags', 'Maletas');
  String get largeSuitcases => _t('Large suitcases', 'Maletas grandes');
  String get largeSuitcaseInfo => _t('Up to 75 × 50 × 30 cm and 25 kg each.',
      'Hasta 75 × 50 × 30 cm y 25 kg cada una.');
  String get carryOns => _t('Carry-ons', 'Equipaje de mano');
  String get carryOnInfo => _t(
      'Up to 55 × 40 × 23 cm. Two carry-ons count as one large suitcase.',
      'Hasta 55 × 40 × 23 cm. Dos piezas de mano cuentan como una maleta grande.');
  String get bagsNoFit => _t(
      "Your luggage doesn't fit our vehicles. Please message your Resort Host.",
      'Tu equipaje no cabe en nuestros vehículos. Escribe a tu Resort Host.');
  String luggageLine(int large, int carryOn) => carryOn == 0
      ? bagsCount(large)
      : _t('$large large · $carryOn carry-ons',
          '$large grandes · $carryOn de mano');
  String vehicleRoom(int large, int carryOn) => carryOn == 0
      ? bagsCount(large)
      : _t('$large large + $carryOn carry-on',
          '$large grandes + $carryOn de mano');
  String get vehicle => _t('Vehicle', 'Vehículo');
  String get pickupInfo => _t(
      'Your driver meets you from your landing time; we follow your flight.',
      'Tu chofer te espera desde tu hora de aterrizaje; seguimos tu vuelo.');
  String get dietInfo => _t('Choose "No restrictions" if nothing applies.',
      'Elige "Sin restricciones" si no aplica.');
  String get rating => _t('Rating', 'Calificación');
  String stars(int n) => _t('$n of 5 stars', '$n de 5 estrellas');
  String get rateInfo => _t('Optional. Goes only to your Resort Host.',
      'Opcional. Solo la ve tu Resort Host.');
  String seats(int n) => _t('$n seats', '$n plazas');
  String get pickupAt => _t('Pickup', 'Recogida');
  String get landingTime => _t('Landing time', 'Hora de aterrizaje');
  String get flightTime => _t('Flight time', 'Hora del vuelo');
  String get pickupTime => _t('Pickup time', 'Hora de recogida');
  String get villaPickup => _t('Pickup at your villa', 'Recogida en tu villa');
  String get internationalFlight => _t('International', 'Internacional');
  String get domesticFlight => _t('Domestic', 'Nacional');
  String get villaPickupInfo => _t(
      'Suggested from your flight: drive time plus 3 h at the airport (2 h domestic). You may leave earlier.',
      'Sugerida según tu vuelo: el trayecto más 3 h en el aeropuerto (2 h si es nacional). Puedes salir antes.');
  String get pickupByResort => _t(
      'Your Resort Host will confirm the pickup time.',
      'Tu Resort Host confirmará la hora de recogida.');
  String largeGroupInfo(int max) => _t(
      'More than $max travelers? Message your Resort Host.',
      '¿Más de $max pasajeros? Escribe a tu Resort Host.');
  String get vehicleOnRequest =>
      _t('Price on request', 'Precio bajo solicitud');

  String issue(FormIssue i) => switch (i) {
        FormIssue.required => _t('Required', 'Obligatorio'),
        FormIssue.invalidTime => _t('Use HH:MM', 'Usa HH:MM'),
        FormIssue.pastTime => _t('Must be in the future', 'Debe ser futura'),
        FormIssue.tooSoon => _t('Too soon — ask your Resort Host',
            'Muy pronto: pídelo a tu Resort Host'),
        FormIssue.dayUnavailable =>
          _t('Day not available', 'Día no disponible'),
        FormIssue.outsideStay =>
          _t('Only during your stay', 'Solo durante tu estancia'),
        FormIssue.notServed =>
          _t('Airport not served', 'Aeropuerto no atendido'),
        FormIssue.overCapacity =>
          _t('Too many for vehicle', 'Excede el vehículo'),
        FormIssue.tooManyBags => _t('Too many bags', 'Demasiadas maletas'),
        FormIssue.tooFewGuests => _t('Too few people', 'Muy pocas personas'),
        FormIssue.tooManyGuests => _t('Too many people', 'Demasiadas personas'),
        FormIssue.ageRequired => _t('Confirm your age', 'Confirma tu edad'),
        FormIssue.emptyCart => _t('Add an item', 'Agrega un artículo'),
        FormIssue.substitutionRequired =>
          _t('Choose an option', 'Elige una opción'),
        FormIssue.termsRequired =>
          _t('Accept the terms', 'Acepta los términos'),
      };

  // Results
  String get orderSent => _t('Order sent', 'Pedido enviado');
  String get bookingSent => _t('Booking sent', 'Reserva enviada');
  String get choiceSaved => _t('Choice saved', 'Elección guardada');
  String get tripSent => _t('Trip sent', 'Viaje enviado');
  String get preferencesSaved =>
      _t('Preferences saved', 'Preferencias guardadas');
  String get ratingSent => _t('Thanks for rating', 'Gracias por calificar');
  String get messageSent => _t('Message sent', 'Mensaje enviado');
  String get sendFailed => _t("Couldn't send", 'No se pudo enviar');
  String get notConfigured => _t('Not available yet', 'Aún no disponible');
  String get checkDetails => _t('Check the details', 'Revisa los datos');

  // Requests
  String get chipActive => _t('Active', 'Activas');
  String get chipDone => _t('Done', 'Listas');
  String get noRequests => _t('No requests', 'Sin solicitudes');
  String get browseServices => _t('Browse services', 'Ver servicios');
  String guests(int n) => _t('$n guests', '$n personas');
  String get requestFallback => _t('Request', 'Solicitud');
  String get arrivalTrip => _t('Arrival transfer', 'Traslado de llegada');
  String get departureTrip => _t('Departure transfer', 'Traslado de salida');
  String get localTrip => _t('Local trip', 'Viaje local');
  String get total => 'Total';
  String get changeInfo => _t(
      'Change or cancel until the resort confirms; then ask your Resort Host.',
      'Cambia o cancela hasta que el resort confirme; luego pregunta a tu Resort Host.');
  String get change => _t('Change', 'Cambiar');
  String get cancelRequest => _t('Cancel', 'Cancelar');
  String get keepRequest => _t('Keep', 'Mantener');
  String cancelConfirm(String name) => _t('Cancel $name?', '¿Cancelar $name?');
  String get requestCancelled => _t('Request cancelled', 'Solicitud cancelada');
  String get requestChanged => _t('Request changed', 'Solicitud cambiada');

  String ordered(String when) => _t('Ordered $when', 'Pedido $when');
  String flight(String number) => _t('Flight $number', 'Vuelo $number');
  String driverLine(String name) => _t('Driver $name', 'Chofer $name');
  String get driver => _t('Driver', 'Chofer');
  String callDriver(String name) => _t('Call $name', 'Llamar a $name');
  String get cancelledByYou => _t('Cancelled by you', 'Cancelada por ti');
  String get route => _t('Route', 'Ruta');
  String bagsCount(int n) => _t('$n bags', '$n maletas');

  String status(RequestStatus s) => switch (s) {
        RequestStatus.received => _t('Received', 'Recibida'),
        RequestStatus.arranging => _t('Arranging', 'Gestionando'),
        RequestStatus.confirmed => _t('Confirmed', 'Confirmada'),
        RequestStatus.preparing => _t('In progress', 'En curso'),
        RequestStatus.onTheWay => _t('On the way', 'En camino'),
        RequestStatus.done => _t('Done', 'Lista'),
        RequestStatus.cancelled => _t('Cancelled', 'Cancelada'),
      };

  // Host chat
  String get message => _t('Message', 'Mensaje');
  String get attachPhoto => _t('Attach photo', 'Adjuntar foto');
  String get removePhoto => _t('Remove photo', 'Quitar foto');
  String get photo => _t('Photo', 'Foto');
  String get noMessages => _t('No messages yet', 'Sin mensajes aún');
  String get you => _t('You', 'Tú');

  // Dates
  static const _monthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  static const _monthsEs = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic'
  ];

  /// "Nov 3" / "3 nov".
  String date(DateTime day) => es
      ? '${day.day} ${_monthsEs[day.month - 1]}'
      : '${_monthsEn[day.month - 1]} ${day.day}';

  static const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _weekdaysEs = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

  /// "Thu Nov 6" / "jue 6 nov" for a resort calendar day.
  String dayDate(DateTime day) =>
      '${(es ? _weekdaysEs : _weekdaysEn)[day.weekday - 1]} ${date(day)}';

  /// A wall clock time as "3:00 PM" in both languages (never 24-hour time).
  String clock(DateTime wall) => _twelveHour(wall.hour, wall.minute);

  /// A `HH:mm` wire time as "3:00 PM"; anything else is shown as given.
  String time(String hhmm) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(hhmm.trim());
    final hour = int.tryParse(match?.group(1) ?? '');
    final minute = int.tryParse(match?.group(2) ?? '');
    if (hour == null || minute == null || hour > 23 || minute > 59) return hhmm;
    return _twelveHour(hour, minute);
  }

  static String _twelveHour(int hour, int minute) =>
      '${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} '
      '${hour < 12 ? 'AM' : 'PM'}';

  /// A pickup time, with its day when it is not the flight's day ("22:00 · Dec 3").
  String pickupLabel(DateTime wall, DateTime? flightDay) =>
      flightDay == null || wall.day == flightDay.day
          ? clock(wall)
          : '${clock(wall)} · ${date(wall)}';
}
