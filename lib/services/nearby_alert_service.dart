import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Alertas de serpentes registradas a menos de 10 km.
///
/// Quem decide quem recebe é o servidor (Edge Function `notify-nearby` e a
/// função SQL `nearby_alert_recipients`). O app só entrega o que o servidor
/// precisa: o token FCM do aparelho, o idioma e a última localização, sempre
/// pelas funções de `0003_nearby_alerts.sql`, que arredondam a posição antes
/// de gravar.
///
/// Tudo aqui é opcional para o resto do app: se o Firebase não subir, a
/// permissão for negada ou a migration ainda não tiver rodado, o app segue
/// normal e o erro só aparece no log.
class NearbyAlertService {

  NearbyAlertService._();

  static final NearbyAlertService instance = NearbyAlertService._();

  /// Fica falso quando o `Firebase.initializeApp` falha (por exemplo no iOS,
  /// que ainda não tem APNs configurado). Aí nenhum método faz nada.
  bool available = false;

  // A explicação antes do pedido do sistema aparece uma vez só. O Android não
  // diferencia "nunca perguntado" de "negado", então a lembrança fica aqui.
  static const String _askedKey = 'nearbyAlertsPermissionAsked';

  final SupabaseClient _supabase = Supabase.instance.client;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  // O firebase_messaging 17 marcou `getToken`/`onTokenRefresh` como
  // obsoletos em favor de `register()`/`onRegistered`, que entregam o
  // Firebase Installation ID. A Edge Function envia pela FCM HTTP v1 com
  // `message.token`, que espera o token de registro clássico, então ele
  // continua sendo o usado aqui. Trocar exige mudar os dois lados juntos.
  // ignore: deprecated_member_use
  Future<String?> _token() => _messaging.getToken();

  GlobalKey<ScaffoldMessengerState>? _messengerKey;

  /// Abre a ficha da espécie. Quem navega é o main.dart, que conhece as
  /// telas: um serviço não deve importar uma tela.
  void Function(int snakeId)? _openSnake;

  String _lang = 'pt';

  bool _initialMessageHandled = false;

  /// Chamado uma vez em main.dart, depois do `Firebase.initializeApp`.
  void attach({
    required GlobalKey<ScaffoldMessengerState> messengerKey,
    required void Function(int snakeId) openSnake,
  }) {
    if (!available) return;

    _messengerKey = messengerKey;
    _openSnake = openSnake;

    // Toque na notificação com o app em segundo plano.
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // Com o app aberto, o Android não mostra o push: vira um aviso na tela.
    FirebaseMessaging.onMessage.listen(_showInApp);

    // Ver `_token`.
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((token) {
      unawaited(_register(token).catchError(
        (e) => debugPrint('NearbyAlertService.onTokenRefresh: $e'),
      ));
    });
  }

  /// Toque na notificação que abriu o app do zero. Chamado pela Home, que é a
  /// primeira tela de quem está logado.
  Future<void> handleInitialMessage() async {
    if (!available || _initialMessageHandled) return;
    _initialMessageHandled = true;

    try {
      final message = await _messaging.getInitialMessage();
      if (message != null) _handleTap(message);
    } catch (e) {
      debugPrint('NearbyAlertService.handleInitialMessage: $e');
    }
  }

  /// Ao entrar na Home: pede a permissão (uma vez, com explicação) e salva o
  /// token e a localização. A localização só vem quando a Home conseguiu
  /// obtê-la, ou seja, quando já existe permissão de localização.
  Future<void> syncOnHome(
      BuildContext context, {
        double? latitude,
        double? longitude,
      }) async {
    if (!available || _supabase.auth.currentUser == null) return;

    _lang = context.locale.languageCode == 'en' ? 'en' : 'pt';

    try {
      if (!await _hasPermission()) {
        if (!context.mounted) return;
        if (!await _askOnce(context)) return;
      }

      final token = await _token();
      if (token == null) return;

      await _register(token, latitude: latitude, longitude: longitude);
    } catch (e) {
      debugPrint('NearbyAlertService.syncOnHome: $e');
    }
  }

  /// O idioma do push acompanha o do app.
  Future<void> updateLanguage(String languageCode) async {
    _lang = languageCode == 'en' ? 'en' : 'pt';

    if (!available || _supabase.auth.currentUser == null) return;

    try {
      if (!await _hasPermission()) return;
      final token = await _token();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('NearbyAlertService.updateLanguage: $e');
    }
  }

  /// Valor do switch nas Configurações. Sem linha no banco, vale o padrão
  /// da tabela: ligado.
  Future<bool> isEnabled() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return true;

    final row = await _supabase
        .from('alert_subscriptions')
        .select('notify_nearby')
        .eq('profile_id', user.id)
        .maybeSingle();

    return row?['notify_nearby'] != false;
  }

  /// Grava o switch. Ao ligar, quem antes recusou a notificação recebe o
  /// pedido do sistema de novo, porque agora é a própria pessoa pedindo.
  ///
  /// Devolve falso quando o alerta ficou ligado mas as notificações do
  /// aparelho continuam bloqueadas, para a tela avisar.
  Future<bool> setEnabled(bool enabled) async {
    await _supabase.rpc(
      'set_nearby_alerts',
      params: {'p_enabled': enabled},
    );

    if (!enabled || !available) return true;

    if (!await _hasPermission()) {
      final settings = await _messaging.requestPermission();
      await _rememberAsked();
      if (!_granted(settings)) return false;
    }

    final token = await _token();
    if (token != null) await _register(token);

    return true;
  }

  /// Antes de sair da conta: este aparelho para de receber os alertas dela.
  Future<void> unregisterDevice() async {
    if (_supabase.auth.currentUser == null) return;

    try {
      await _supabase.rpc('clear_alert_device');
    } catch (e) {
      debugPrint('NearbyAlertService.unregisterDevice: $e');
    }
  }

  Future<void> _register(
      String token, {
        double? latitude,
        double? longitude,
      }) async {
    if (_supabase.auth.currentUser == null) return;

    await _supabase.rpc('register_alert_device', params: {
      'p_fcm_token': token,
      'p_lang': _lang,
      'p_lat': latitude,
      'p_lng': longitude,
    });
  }

  Future<bool> _hasPermission() async =>
      _granted(await _messaging.getNotificationSettings());

  bool _granted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

  /// Explica o alerta e, se a pessoa aceitar, abre o pedido do sistema. Não
  /// pergunta de novo depois da primeira vez, aceitando ou não.
  Future<bool> _askOnce(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) == true) return false;

    if (!context.mounted) return false;

    final wants = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: Text("nearby_alerts_dialog_title".tr()),
        content: Text("nearby_alerts_dialog_body".tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text("nearby_alerts_dialog_later".tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text("nearby_alerts_dialog_allow".tr()),
          ),
        ],
      ),
    );

    await _rememberAsked();

    if (wants != true) return false;

    return _granted(await _messaging.requestPermission());
  }

  Future<void> _rememberAsked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_askedKey, true);
  }

  int? _snakeIdOf(RemoteMessage message) {
    if (message.data['type'] != 'nearby_sighting') return null;
    return int.tryParse(message.data['snake_id']?.toString() ?? '');
  }

  void _handleTap(RemoteMessage message) {
    final snakeId = _snakeIdOf(message);
    if (snakeId == null || _supabase.auth.currentUser == null) return;
    _openSnake?.call(snakeId);
  }

  void _showInApp(RemoteMessage message) {
    final snakeId = _snakeIdOf(message);
    final notification = message.notification;
    if (snakeId == null || notification == null) return;

    _messengerKey?.currentState?.showSnackBar(
      SnackBar(
        content: Text(
          [notification.title, notification.body]
              .whereType<String>()
              .join('\n'),
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: "nearby_alert_view".tr(),
          onPressed: () => _openSnake?.call(snakeId),
        ),
      ),
    );
  }
}
