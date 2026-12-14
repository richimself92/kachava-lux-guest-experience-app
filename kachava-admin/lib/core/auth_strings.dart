/// EN/ES copy of the staff sign-in (ADR-014).
class AuthStrings {
  const AuthStrings(this.isEs);

  final bool isEs;

  String _t(String en, String es) => isEs ? es : en;

  String get title => _t('Command Center', 'Command Center');
  String get subtitle => _t('Sign in with your Kachava Microsoft account.',
      'Inicia sesión con tu cuenta Microsoft de Kachava.');
  String get signIn =>
      _t('Sign in with Microsoft', 'Iniciar sesión con Microsoft');
  String get signingIn => _t('Signing in…', 'Iniciando sesión…');
  String get notRegistered => _t(
      'Your account is not registered as staff. Ask a Resort Host admin.',
      'Tu cuenta no está registrada como staff. Pide acceso a un administrador.');
  String get failed => _t("Couldn't sign in. Try again.",
      'No se pudo iniciar sesión. Inténtalo de nuevo.');
  String get signOut => _t('Sign out', 'Cerrar sesión');
}
