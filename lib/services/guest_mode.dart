import 'package:shared_preferences/shared_preferences.dart';

/// Modo visitante: usar o app sem conta, pensado para emergência.
///
/// É só um flag no aparelho. Não cria sessão nem usuário no Supabase (nada de
/// login anônimo), então o visitante usa o papel `anon`, que só lê a tabela
/// `snakes` (0004_snakes_anon_select.sql). Nada é salvo: sem upload da foto,
/// sem `snake_historic`, sem localização, sem token de notificação.
///
/// O valor é lido uma vez no `main` e depois consultado direto em
/// [isActive], porque as telas precisam dele de forma síncrona no build.
class GuestMode {

  const GuestMode._();

  static const String _key = 'guest_mode';

  static bool _active = false;

  static bool get isActive => _active;

  /// Lê o flag salvo. Com uma sessão válida, a conta vale mais que o flag:
  /// ele é apagado, para um login antigo nunca ficar escondido atrás do
  /// modo visitante.
  static Future<void> load({required bool hasSession}) async {
    final prefs = await SharedPreferences.getInstance();

    if (hasSession) {
      _active = false;
      await prefs.remove(_key);
      return;
    }

    _active = prefs.getBool(_key) ?? false;
  }

  static Future<void> enter() async {
    _active = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  /// Ao entrar numa conta, criar uma, ou tocar em "Criar conta / Entrar".
  static Future<void> exit() async {
    _active = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
