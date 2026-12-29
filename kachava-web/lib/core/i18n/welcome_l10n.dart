import '../../domain/journey.dart';
import 'l10n.dart';

/// Controls of the welcome modal (EN/ES). Its story and slides are resort
/// content and come from the API (`portal.welcomeModal`).
extension WelcomeL10n on L10n {
  String _w(String en, String esText) => es ? esText : en;

  String get welcomePrimary =>
      _w('Personalize my stay', 'Personalizar mi estancia');

  /// The primary button names what it opens: the stay's next task.
  String welcomePrimaryFor(JourneyTask? next) => switch (next) {
        null => _w('See my stay', 'Ver mi estancia'),
        JourneyTask(core: CoreTask.rating) =>
          _w('Rate my stay', 'Calificar mi estancia'),
        JourneyTask(step: 3) =>
          _w('Prepare my departure', 'Preparar mi salida'),
        JourneyTask(step: 2) => _w('Plan my stay', 'Planear mi estancia'),
        _ => welcomePrimary,
      };
  String get welcomeSecondary =>
      _w('Explore my villa portal', 'Explorar mi portal');
  String get welcomeReplay => _w('Discover your stay', 'Descubre tu estancia');
  String get previousSlide => _w('Previous', 'Anterior');
  String get nextSlide => _w('Next', 'Siguiente');

  /// "Slide 2 of 6", announced when the slide changes.
  String slideOf(int index, int total) =>
      _w('Slide $index of $total', 'Diapositiva $index de $total');
}
