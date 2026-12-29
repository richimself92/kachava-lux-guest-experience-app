/// EN/ES strings of Settings → Guest portal (the guest Home content).
class PortalStrings {
  const PortalStrings(this.isEs);

  final bool isEs;
  String _t(String en, String es) => isEs ? es : en;

  String get guestPortal => _t('Guest portal', 'Portal del huésped');
  String get guestPortalInfo => _t(
      'What guests see on Home. Empty fields stay hidden.',
      'Lo que ven los huéspedes en Inicio. Los campos vacíos no se muestran.');

  // Welcome modal (first visit)
  String get welcomeModal => _t('Welcome modal', 'Modal de bienvenida');
  String get welcomeModalInfo => _t(
      'Opens once on the guest\'s first visit: a short story and the services beyond lodging.',
      'Se abre una vez en la primera visita: una historia breve y los servicios más allá del alojamiento.');
  String get showOnFirstVisit =>
      _t('Show on the first visit', 'Mostrar en la primera visita');
  String get eyebrow => _t('Eyebrow', 'Antetítulo');
  String get headline => _t('Headline', 'Encabezado');
  String get headlineInfo => _t('{firstName} becomes the guest\'s first name.',
      '{firstName} se reemplaza por el nombre del huésped.');
  String get story => _t('Story', 'Historia');
  String get welcomeSlides => _t('Slides', 'Diapositivas');
  String get packageCopy =>
      _t('Package stays (VPO)', 'Estancias con paquete (VPO)');
  String get packageCopyInfo => _t(
      'What package guests read instead. Empty fields use the copy above.',
      'Lo que leen los huéspedes con paquete. Los campos vacíos usan el texto de arriba.');

  // Welcome banner
  String get welcomeBanner => _t('Welcome banner', 'Banner de bienvenida');
  String get title => _t('Title', 'Título');
  String get subtitle => _t('Subtitle', 'Subtítulo');
  String get heroImage => _t('Hero image', 'Imagen principal');
  String get imageInfo => _t(
      'An https:// link, a bundled assets/… image or a catalog upload path.',
      'Un enlace https://, una imagen assets/… incluida o una ruta del catálogo.');
  String get heroImageInfo => _t(
      'Optional. Empty uses the villa photo. $imageInfo',
      'Opcional. Vacío usa la foto de la villa. $imageInfo');

  // Directory
  String get directory =>
      _t('Villa & Guest Directory', 'Directorio de Villa y huésped');
  String get checkInInstructions =>
      _t('Check-In Instructions', 'Instrucciones de check-in');
  String get villaInformation =>
      _t('Villa Information', 'Información de tu Villa');
  String get houseRules =>
      _t('House Rules & Policies', 'Reglas y políticas de la casa');

  // Map
  String get mapDirections => _t('Map & Directions', 'Mapa y cómo llegar');
  String get address => _t('Address', 'Dirección');
  String get coordinates => _t('Coordinates', 'Coordenadas');
  String get mapLink => _t('Map link', 'Enlace del mapa');

  // Featured slides
  String get featured => _t('Featured', 'Destacados');
  String get featuredInfo => _t(
      'Home carousel. Each slide opens a catalog service or an external link.',
      'Carrusel de Inicio. Cada slide abre un servicio del catálogo o un enlace externo.');
  String get addSlide => _t('Add slide', 'Agregar slide');
  String slide(int n) => 'Slide $n';
  String get image => _t('Image', 'Imagen');
  String get opensService => _t('Opens service', 'Abre servicio');
  String get noService => _t('None', 'Ninguno');
  String get externalLink => _t('External link', 'Enlace externo');
  String get remove => _t('Remove', 'Quitar');
  String get noSlides => _t('No slides yet', 'Aún no hay slides');

  // Guest information
  String get guestInfo =>
      _t('Guest information', 'Información para el huésped');
  String get guestInfoTip => _t(
      'Frequent questions and emergency numbers, shown in the guest directory.',
      'Preguntas frecuentes y números de emergencia, en el directorio del huésped.');
  String get question => _t('Question', 'Pregunta');
  String get answer => _t('Answer', 'Respuesta');
  String questionNumber(int n) => _t('Question $n', 'Pregunta $n');
  String get addFaq => _t('Add question', 'Agregar pregunta');
  String get emergencyNumbers =>
      _t('Emergency numbers', 'Números de emergencia');
  String numberLabel(int n) => _t('Number $n', 'Número $n');
  String get addNumber => _t('Add number', 'Agregar número');
  String get contactName => _t('Name', 'Nombre');
  String get phone => _t('Phone', 'Teléfono');

  // Contact & socials
  String get contact => _t('Contact & socials', 'Contacto y redes');
  String get messagingPhone => _t('Messaging phone', 'Teléfono de mensajes');
  String get reservationsEmail =>
      _t('Reservations email', 'Correo de reservaciones');
  String get footerFinePrint => _t('Footer fine print', 'Texto legal del pie');
  String get urgentPhone => _t('Urgent phone', 'Teléfono urgente');
  String get urgentPhoneTip => _t(
      'Guests call it when something cannot wait. Empty hides the button.',
      'El huésped llama si algo no puede esperar. Vacío oculta el botón.');
  String get responseTime => _t('Reply time', 'Tiempo de respuesta');
  String get responseTimeTip => _t(
      'Shown under the Resort Host, e.g. "Usually within 15 minutes".',
      'Se muestra bajo el Resort Host, ej. "Normalmente en 15 minutos".');

  // Validation
  String get fullLink =>
      _t('Use a full https:// link', 'Usa un enlace https:// completo');
  String get validEmail =>
      _t('Enter a valid email', 'Escribe un correo válido');
}
