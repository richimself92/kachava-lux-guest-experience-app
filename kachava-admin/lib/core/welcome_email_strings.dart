import '../domain/welcome_email.dart';

/// EN/ES copy of the welcome email section and dialog.
class WelcomeEmailStrings {
  const WelcomeEmailStrings(this.isEs);

  final bool isEs;

  String _t(String en, String es) => isEs ? es : en;

  String get title => _t('Welcome email', 'Email de bienvenida');
  String get sectionInfo => _t(
      'You review it first; nothing is sent on its own.',
      'Primero lo revisas; nada se envía solo.');
  String get open => _t('Preview & send', 'Vista previa y enviar');
  String get resend => _t('Resend', 'Reenviar');

  String get to => _t('To', 'Para');
  String get toInfo =>
      _t('May be whoever booked.', 'Puede ser quien hizo la reserva.');
  String get language => _t('Language', 'Idioma');
  String get guestTitle => _t('Title', 'Tratamiento');
  String get greetingName => _t('Greeting name', 'Nombre en el saludo');
  String get letter => _t('Letter', 'Carta');
  Map<String, String> get letters => {
        '03': _t('With link', 'Con enlace'),
        '04': _t('No link', 'Sin enlace'),
      };

  /// "Ms" is only offered for an English letter; Spanish has no third title.
  String titleLabel(GuestTitle? title) => switch (title) {
        GuestTitle.mr => _t('Mr', 'Sr.'),
        GuestTitle.mrs => _t('Mrs', 'Sra.'),
        GuestTitle.ms => 'Ms',
        null => _t('None', 'Ninguno'),
      };

  String status(WelcomeEmailStatus status) => switch (status) {
        WelcomeEmailStatus.sending => _t('Sending', 'Enviando'),
        WelcomeEmailStatus.sent => _t('Sent', 'Enviado'),
        WelcomeEmailStatus.failed => _t('Failed', 'Falló'),
        WelcomeEmailStatus.unconfirmed => _t('Unconfirmed', 'Sin confirmar'),
      };

  /// [when] is already in resort time.
  String statusLine(WelcomeEmailRecord record, String when) =>
      record.status == WelcomeEmailStatus.sent
          ? _t('Sent $when to ${record.to}', 'Enviado el $when a ${record.to}')
          : '$when · ${record.to}';

  String get linkOutdated => _t(
      'Guest link changed. Resend.', 'El enlace del huésped cambió. Reenvía.');
  String blocker(WelcomeBlocker blocker) => switch (blocker) {
        WelcomeBlocker.otaStay => _t('Booked by an OTA. Paste it in Cloudbeds.',
            'Reserva de OTA. Pégalo en Cloudbeds.'),
        WelcomeBlocker.stayClosed =>
          _t('Stay is closed.', 'La estancia está cerrada.'),
        WelcomeBlocker.noEmail =>
          _t('No guest email.', 'Sin email del huésped.'),
      };
  String get notConfirmed =>
      _t('Not confirmed in Cloudbeds.', 'Sin confirmar en Cloudbeds.');
  String get notConfirmedChip => _t('Not confirmed', 'Sin confirmar');
  String outsideOfficeHours(OfficeHours h) => _t(
      'Outside office hours (${h.start}-${h.end})',
      'Fuera del horario de oficina (${h.start}-${h.end})');

  String get editEmail => _t('Edit email', 'Editar email');
  String get guestEmail => _t("Guest's email", 'Email del huésped');
  String get save => _t('Save', 'Guardar');
  String get invalidEmail => _t('Check the email', 'Revisa el email');
  String get emailNotSaved =>
      _t('Email not saved. Try again.', 'Email no guardado. Intenta de nuevo.');

  String get alreadyWelcomed => _t('Already welcomed', 'Ya recibió bienvenida');
  String get confirmWelcomed =>
      _t('Mark as already welcomed?', '¿Marcar que ya recibió bienvenida?');
  String get mark => _t('Mark', 'Marcar');
  String get undo => _t('Undo', 'Deshacer');
  String markChip(WelcomeMarkKind kind) => switch (kind) {
        WelcomeMarkKind.handled => alreadyWelcomed,
        WelcomeMarkKind.contactRequested =>
          queueState(WelcomeQueueState.waitingGuest),
      };
  String get markFailed =>
      _t('Could not save. Try again.', 'No se pudo guardar. Intenta de nuevo.');
  String get copiedNotMarked => _t(
      'Copied, but not saved as requested. Copy again.',
      'Copiado, pero no quedó como solicitado. Copia de nuevo.');

  String queueTab(int? count) =>
      _t('Welcome emails', 'Emails de bienvenida') +
      (count == null ? '' : ' ($count)');
  String get queueInfo => _t(
      'Arrivals whose welcome still needs a person. Nothing is sent on its own.',
      'Llegadas cuya bienvenida aún necesita a una persona. Nada se envía solo.');
  String get queueEmpty => _t('Nothing to approve', 'Nada por aprobar');
  String get needs => _t('Needs', 'Falta');
  String queueState(WelcomeQueueState state) => switch (state) {
        WelcomeQueueState.toApprove =>
          _t('Approve and send', 'Aprobar y enviar'),
        WelcomeQueueState.unconfirmed =>
          _t('Check if it arrived', 'Verificar si llegó'),
        WelcomeQueueState.linkChanged =>
          _t('Resend: link changed', 'Reenviar: cambió el enlace'),
        WelcomeQueueState.askContact => _t('Ask for contact', 'Pedir contacto'),
        WelcomeQueueState.waitingGuest =>
          _t('Waiting for guest', 'Esperando al huésped'),
        WelcomeQueueState.noEmail => _t('Add email', 'Agregar email'),
      };

  String get notConfigured => _t(
      'Email sending is not set up.', 'El envío de email no está configurado.');

  String get loadingPreview =>
      _t('Loading preview', 'Cargando la vista previa');
  String get previewFailed =>
      _t('Could not load the preview.', 'No se pudo cargar la vista previa.');
  String get retry => _t('Retry', 'Reintentar');
  String get cancel => _t('Cancel', 'Cancelar');
  String get send => _t('Send', 'Enviar');
  String get sending => _t('Sending…', 'Enviando…');
  String get sent => _t('Welcome email sent', 'Email de bienvenida enviado');
  String get copy => _t('Copy message', 'Copiar mensaje');
  String get copied => _t('Copied', 'Copiado');
  String get copyFailed => _t('Could not copy. Select the text instead.',
      'No se pudo copiar. Selecciona el texto.');
  String confirmResend(String to) => _t('Resend to $to?', '¿Reenviar a $to?');

  /// "Check the Sent folder": also the tooltip of an unconfirmed email.
  String get unconfirmed => _t(
      'Not confirmed. Check the Sent folder before resending.',
      'Sin confirmar. Revisa Enviados antes de reenviar.');
  String failure(WelcomeSendFailure failure) => switch (failure) {
        WelcomeSendFailure.conflict => _t(
            'Already sent, or the email changed. Review and try again.',
            'Ya se envió o el email cambió. Revisa e intenta de nuevo.'),
        WelcomeSendFailure.blocked => _t('This email cannot be sent now.',
            'Este email no se puede enviar ahora.'),
        WelcomeSendFailure.rejected => _t(
            'Not sent: the mail service refused it.',
            'No se envió: el servicio de correo lo rechazó.'),
        WelcomeSendFailure.notConfigured => _t(
            'Not sent: email sending is not set up.',
            'No se envió: el envío de email no está configurado.'),
        WelcomeSendFailure.notSent => _t('Could not send. Try again.',
            'No se pudo enviar. Intenta de nuevo.'),
        WelcomeSendFailure.unconfirmed => unconfirmed,
      };
}
