import '../domain/admin_service.dart';

/// EN/ES copy of the Services catalog screens. Labels are 1-3 words; the
/// explanations live in ⓘ tooltips ([tip]). Spanish is never machine-made.
class ServiceCatalogStrings {
  const ServiceCatalogStrings(this.isEs);

  final bool isEs;

  String t(String en, String es) => isEs ? es : en;

  // Screens and states.
  String get services => t('Services', 'Servicios');
  String get newService => t('New service', 'Nuevo servicio');
  String get noServices => t('No services yet', 'Aún no hay servicios');
  String get catalog => t('Catalog', 'Catálogo');
  String get requests => t('Requests', 'Solicitudes');
  String get notConfigured =>
      t('Catalog not connected', 'Catálogo sin conexión');
  String get servicesInfo => t('One catalog; sections are filtered views.',
      'Un solo catálogo; las secciones son vistas filtradas.');

  // Columns and filters.
  String get order => t('Order', 'Orden');
  String get name => t('Name', 'Nombre');
  String get section => t('Section', 'Sección');
  String get use => t('Use', 'Uso');
  String get price => t('Price', 'Precio');
  String get status => t('Status', 'Estado');
  String get photo => t('Photo', 'Foto');

  /// Title of the collapsed section with the rarely used fields.
  String get more => t('More options', 'Más opciones');

  // Booking questions (golf rental, pillow bedroom...).
  String get questions => t('Booking questions', 'Preguntas al reservar');
  String get questionsTip => t(
      'Asked after the booking form; answers reach the team with the request.',
      'Se preguntan después del formulario; las respuestas llegan al equipo con la solicitud.');
  String get addQuestion => t('Add question', 'Agregar pregunta');
  String get removeQuestion => t('Remove question', 'Quitar pregunta');
  String questionNumber(int n) => t('Question $n', 'Pregunta $n');
  String get questionId => t('Code', 'Código');
  String get questionIdTip => t(
      'Lowercase letters, digits and _ (e.g. club_rental). Keep it once saved.',
      'Minúsculas, números y _ (ej. club_rental). No lo cambies una vez guardado.');
  String get questionIdFormat => t('Use a-z, 0-9 and _', 'Usa a-z, 0-9 y _');
  String get questionLabel => t('Question', 'Pregunta');
  String get answerType => t('Answer', 'Respuesta');
  String answerTypeLabel(QuestionType type) => switch (type) {
        QuestionType.yesNo => t('Yes / No', 'Sí / No'),
        QuestionType.choice => t('One option', 'Una opción'),
        QuestionType.multiChoice => t('Several options', 'Varias opciones'),
        QuestionType.number => t('Number', 'Número'),
        QuestionType.text => t('Text', 'Texto'),
      };
  String get askEachGuest => t('Ask each guest', 'Preguntar a cada huésped');
  String get answerRequired => t('Required', 'Obligatoria');
  String get onlyIf => t('Only if', 'Solo si');
  String get always => t('Always', 'Siempre');
  String get answerEquals => t('Answer is', 'La respuesta es');
  String get answerEqualsTip => t(
      'true or false for Yes / No; the option code for choices.',
      'true o false para Sí / No; el código de la opción para opciones.');
  String get options => t('Options', 'Opciones');
  String get addOption => t('Add option', 'Agregar opción');
  String get minBedrooms => t('Min. bedrooms', 'Recámaras mín.');
  String get minBedroomsTip => t(
      'Shown only in villas with at least this many bedrooms.',
      'Solo se muestra en villas con al menos estas recámaras.');
  String get timeWindow => t('Bookable times', 'Horario disponible');
  String get timeWindowTip => t(
      'HH:mm-HH:mm. Only time slots starting inside it (empty = all).',
      'HH:mm-HH:mm. Solo horarios que empiezan dentro (vacío = todos).');

  // Rate plan package (Phase 2).
  String get package => t('Included in package', 'Incluido en paquete');
  String get packageTip => t(
      'Stays of the checked rate plan get these bookings free.',
      'Las estancias del plan marcado reciben estas reservas sin cargo.');
  String planLabel(RatePlan plan) => switch (plan) {
        RatePlan.standard => t('Standard rate', 'Tarifa estándar'),
        RatePlan.vpo => t('VPO package', 'Paquete VPO'),
      };
  String includedIn(RatePlan plan) =>
      t('Included in ${planLabel(plan)}', 'Incluido en ${planLabel(plan)}');
  String get packageQuantity => t('Quantity', 'Cantidad');
  String get packageQuantityTip => t('Per stay. Transport counts round trips.',
      'Por estancia. El transporte cuenta viajes redondos.');
  String get perNight => t('Per night', 'Por noche');
  String get choiceGroup => t('Choice group', 'Grupo de elección');
  String get choiceGroupTip => t(
      'Same group = alternatives, e.g. BESPOKE_CHOICE: golf or massages.',
      'Mismo grupo = alternativas, p. ej. BESPOKE_CHOICE: golf o masajes.');
  String get choiceOption => t('Option', 'Opción');
  String get choiceOptionTip => t(
      'Services with the same option share the units (e.g. MASSAGE).',
      'Servicios con la misma opción comparten las unidades (p. ej. MASSAGE).');
  String get onlyItem => t('Only this item', 'Solo este item');
  String get anyItem => t('Any item', 'Cualquier item');

  // General fields.
  String get type => t('Type', 'Tipo');
  String get shortText => t('Short text', 'Texto corto');
  String get description => t('Description', 'Descripción');
  String get category => t('Category', 'Categoría');
  String get tags => t('Tags', 'Etiquetas');
  String get featured => t('Featured', 'Destacado');
  String get nameRequired => t('Name required', 'Nombre obligatorio');
  String get tagsTip => t('Separate with commas.', 'Separa con comas.');
  String get kindTip => t('Fixed after saving.', 'No cambia al guardar.');

  // Images.
  String get cover => t('Cover', 'Portada');
  String get gallery => t('Gallery', 'Galería');
  String get addPhoto => t('Add photo', 'Agregar foto');
  String get altEn => t('Alt EN', 'Alt EN');
  String get altEs => t('Alt ES', 'Alt ES');
  String get usageRights => t('Usage rights', 'Derechos de uso');
  String get usageRightsTip =>
      t('Kachava may use this photo.', 'Kachava puede usar esta foto.');
  String get confirmRights =>
      t('Confirm usage rights', 'Confirma los derechos');
  String get galleryTip => t('Up to 8 photos.', 'Hasta 8 fotos.');

  // Pricing and availability.
  String get pricing => t('Pricing', 'Precio');
  String get amount => t('Amount (USD)', 'Monto (USD)');
  String get chargeToFolio => t('Charge to folio', 'Cargar al folio');
  String get priceNote => t('Price note', 'Nota de precio');
  String get amountTip => t(
      'Empty when items carry the price.', 'Vacío si los ítems tienen precio.');
  String get days => t('Days', 'Días');
  String get timeSlots => t('Time slots', 'Horarios');
  String get blockedDates => t('Blocked dates', 'Fechas bloqueadas');
  String get leadTime => t('Lead time (h)', 'Anticipación (h)');
  String get cancelBy => t('Cancel by (h)', 'Cancelar hasta (h)');
  String get minGuests => t('Min guests', 'Mín. personas');
  String get maxGuests => t('Max guests', 'Máx. personas');
  String get villasPerSlot => t('Villas per time slot', 'Villas por horario');
  String get autoConfirm =>
      t('Confirm automatically', 'Confirmar automáticamente');
  String get autoConfirmTip => t(
      'Guest bookings are confirmed as soon as their time slot is free. Off: staff confirm each one.',
      'Las reservas se confirman en cuanto su horario está libre. Apagado: el equipo confirma cada una.');
  String get duration => t('Duration (min)', 'Duración (min)');
  String get offered => t('Offered', 'Se ofrece');
  String get blockedTip =>
      t('YYYY-MM-DD, separated by commas.', 'AAAA-MM-DD, separadas por comas.');

  // Guest info.
  String get includes => t("What's included", 'Qué incluye');
  String get excludes => t('Excludes', 'No incluye');
  String get whatToBring => t('What to bring', 'Qué llevar');
  String get location => t('Location', 'Lugar');
  String get restrictions => t('Restrictions', 'Restricciones');
  String get cancellation => t('Cancellation', 'Cancelación');
  String get terms => t('Terms & conditions', 'Términos y condiciones');
  String get termsTip => t(
      'Shown to guests before they order; they must '
          'accept it.',
      'Se muestra al huésped antes de pedir; debe aceptarlo.');
  String maxChars(int max) => t('Max $max characters', 'Máx. $max caracteres');

  // Operation.
  String get provider => t('Provider', 'Proveedor');
  String get department => t('Department', 'Departamento');
  String get responsible => t('Responsible', 'Responsable');
  String get needsConfirmation =>
      t('Needs confirmation', 'Requiere confirmación');
  String get internalNotes => t('Internal notes', 'Notas internas');
  String get none => t('None', 'Ninguno');
  String get operationTip =>
      t('Staff only; guests never see it.', 'Solo staff; el huésped no lo ve.');

  // Items.
  /// Title of the inline items list of [kind].
  String itemsTitle(ServiceKind kind) => switch (kind) {
        ServiceKind.bar ||
        ServiceKind.villaStocking =>
          t('Products', 'Productos'),
        ServiceKind.breakfast || ServiceKind.specialMenu => t('Menus', 'Menús'),
        ServiceKind.transport => t('Vehicles', 'Vehículos'),
        _ => t('Options', 'Opciones'),
      };
  String get newItem => t('New item', 'Nuevo ítem');
  String get noItems => t('No items yet', 'Aún no hay ítems');
  String get saveFirst =>
      t('Save the service first', 'Guarda el servicio primero');
  String get itemPrice => t('Price (USD)', 'Precio (USD)');
  String get itemPriceTip =>
      t('Empty uses the service price.', 'Vacío usa el precio del servicio.');
  String get dietaryTags => t('Dietary tags', 'Etiquetas dietéticas');
  String get allergens => t('Allergens', 'Alérgenos');
  String get origin => t('Origin', 'Origen');
  String get unit => t('Unit', 'Unidad');
  String get storage => t('Storage', 'Almacenamiento');
  String get passengers => t('Passengers', 'Pasajeros');
  String get luggage => t('Large suitcases', 'Maletas grandes');
  String get carryOns => t('Carry-ons', 'Equipaje de mano');

  // Pre-stocking: admin-only sourcing and weight pricing.
  String get sku => t('SKU', 'SKU');
  String get skuTip =>
      t('Unique code; admin only.', 'Código único; solo admin.');
  String get netCost => t('Net cost (MXN)', 'Costo neto (MXN)');
  String get sourceLink => t('Source link', 'Enlace de origen');
  String get adminOnlyTip =>
      t('Admin only; guests never see it.', 'Solo admin; el huésped no lo ve.');
  String get byWeight => t('Priced by weight (oz)', 'Precio por peso (oz)');
  String get byWeightTip => t('Guest picks portions × oz; price is per oz.',
      'El huésped elige porciones × oz; el precio es por oz.');
  String get pricePerOz => t('Price per oz (USD)', 'Precio por oz (USD)');
  String get ozOptions => t('Oz per portion', 'Oz por porción');
  String get ozOptionsTip => t('Whole oz 1–64, up to 10, comma separated.',
      'Oz enteras 1–64, hasta 10, separadas por comas.');
  String perOz(String money) => '$money / oz';

  // Status actions and toasts.
  String get activate => t('Activate', 'Activar');
  String get deactivate => t('Deactivate', 'Desactivar');
  String confirmStatus(CatalogStatus next, {bool item = false}) {
    final noun = item ? t('item', 'ítem') : t('service', 'servicio');
    return next == CatalogStatus.active
        ? t('Activate this $noun?', '¿Activar este $noun?')
        : t('Deactivate this $noun?', '¿Desactivar este $noun?');
  }

  String get delete => t('Delete service', 'Eliminar servicio');
  String get deleteQ => t('Delete this service?', '¿Eliminar este servicio?');
  String get deleteHint =>
      t("This can't be undone.", 'Esta acción no se puede deshacer.');
  String get deleted => t('Service deleted', 'Servicio eliminado');
  String get hasOpenWork => t('Has open requests: close them or deactivate',
      'Tiene solicitudes abiertas: ciérralas o desactívalo');

  String get saved => t('Service saved', 'Servicio guardado');
  String get itemSaved => t('Item saved', 'Ítem guardado');
  String statusChanged(CatalogStatus now) => now == CatalogStatus.active
      ? t('Now active', 'Ahora activo')
      : t('Now deactivated', 'Ahora desactivado');

  // Inline validation (<= 5 words).
  String range(int min, int max) => t('Use $min–$max', 'Usa $min–$max');
  String get wholeNumber => t('Whole number', 'Número entero');
  String get invalidAmount => t('Invalid amount', 'Monto inválido');
  String get timeFormat => t('Use HH:mm', 'Usa HH:mm');
  String get endAfterStart => t('End after start', 'Fin después del inicio');
  String get dateFormat => t('Use YYYY-MM-DD', 'Usa AAAA-MM-DD');
  String get codesFormat => t('Invalid codes', 'Códigos inválidos');
  String get invalidOz => t('Use 1–64, up to 10', 'Usa 1–64, hasta 10');
  String get invalidUrl => t('Use an http(s) link', 'Usa un enlace http(s)');
  String get priceRequired => t('Price required', 'Precio obligatorio');

  /// One 422 detail as a short label ("Cover required").
  String problem(String raw) {
    if (raw == 'cover image is required') {
      return t('Cover required', 'Portada obligatoria');
    }
    final match = RegExp(r'^(name|shortDescription)\.(en|es) is required$')
        .firstMatch(raw);
    if (match == null) return raw;
    final field = match.group(1) == 'name' ? name : shortText;
    final lang = match.group(2)!.toUpperCase();
    return t('$field $lang required', '$field $lang obligatorio');
  }

  String problems(List<String> raw) => raw.map(problem).join(' · ');
}
