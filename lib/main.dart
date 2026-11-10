import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:snakes_of_imt/firebase_options.dart';
import 'package:snakes_of_imt/screens/home.dart';
import 'package:snakes_of_imt/screens/login.dart';
import 'package:snakes_of_imt/screens/snake_information.dart';
import 'package:snakes_of_imt/services/guest_mode.dart';
import 'package:snakes_of_imt/services/nearby_alert_service.dart';
import 'package:snakes_of_imt/services/snake_info.dart';
import 'package:snakes_of_imt/theme/app_page_route.dart';
import 'package:snakes_of_imt/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:easy_localization/easy_localization.dart';

/// Permite voltar ao login de fora de qualquer tela, quando a sessão acaba.
final navigatorKey = GlobalKey<NavigatorState>();

/// Permite mostrar um aviso de fora de qualquer tela (o alerta de serpente
/// próxima que chega com o app aberto).
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

void main() async {

  WidgetsFlutterBinding.ensureInitialized();

  // Trava o app apenas na vertical (nunca rotaciona)
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await EasyLocalization.ensureInitialized();

  await Supabase.initialize(

    url:
    'https://onisczwmchpouqrkxhli.supabase.co',

    anonKey:
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9uaXNjendtY2hwb3Vxcmt4aGxpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgxMDUzOTcsImV4cCI6MjA5MzY4MTM5N30.XgGudHdIjJiIVOKG4i07UueyO3bA3tKcKdf4zCzzbnM',

    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );

  // Modo visitante: lido antes do runApp, porque decide a tela inicial.
  await GuestMode.load(
    hasSession: Supabase.instance.client.auth.currentSession != null,
  );

  // Os alertas de serpentes próximas dependem do Firebase, o resto do app
  // não: se ele não subir, o app abre normalmente, só sem os alertas.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    NearbyAlertService.instance.available = true;
  } catch (e) {
    debugPrint('Firebase indisponível, alertas desligados: $e');
  }

  NearbyAlertService.instance.attach(
    messengerKey: scaffoldMessengerKey,
    openSnake: abrirFichaDoAlerta,
  );

  // O app serve para emergências: quem entrou uma vez não digita senha de
  // novo. O Supabase já guarda a sessão no aparelho e a renova sozinho; a
  // tela inicial só precisa respeitar isso (ver `MyApp`).
  //
  // A volta ao login fica toda aqui: o Supabase avisa `signedOut` tanto quando
  // a pessoa sai pelas Configurações quanto quando a sessão salva deixa de
  // valer (senha trocada, conta removida), e nos dois casos o destino é o
  // mesmo.
  Supabase.instance.client.auth.onAuthStateChange.listen((estado) {
    // Entrou numa conta (login ou cadastro com sessão): deixa de ser
    // visitante, venha de onde vier o login.
    if (estado.event == AuthChangeEvent.signedIn && GuestMode.isActive) {
      GuestMode.exit();
    }

    if (estado.event == AuthChangeEvent.signedOut) {
      navigatorKey.currentState?.pushAndRemoveUntil(
        AppPageRoute(
          builder: (_) => const LoginPage(),
          transition: AppTransition.fade,
        ),
        (route) => false,
      );
    }
  });

  runApp(

    EasyLocalization(

      supportedLocales: const [

        Locale('pt', 'BR'),
        Locale('en', 'US'),
      ],

      path: 'assets/translations',

      fallbackLocale:
      const Locale('pt', 'BR'),

      startLocale:
      const Locale('pt', 'BR'),

      child: const MyApp(),
    ),
  );
}

/// Toque no alerta de serpente próxima: abre a ficha da espécie. Sem foto e
/// sem confiança, como no catálogo, porque o avistamento é de outra pessoa.
Future<void> abrirFichaDoAlerta(int snakeId) async {

  try {
    final snake = await SnakeInformationService().getSnakeById(snakeId);
    if (snake == null) return;

    navigatorKey.currentState?.push(
      AppPageRoute(
        builder: (_) => SnakeInformationScreen(
          snake: snake,
          confidence: 0,
          imageUrl: '',
        ),
        transition: AppTransition.slide,
      ),
    );
  } catch (e) {
    debugPrint('abrirFichaDoAlerta: $e');
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text("nearby_alert_open_error".tr())),
    );
  }
}

class MyApp extends StatelessWidget {

  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {

    return MaterialApp(

      debugShowCheckedModeBanner: false,

      title: 'OphidIA',

      locale: context.locale,

      supportedLocales:
      context.supportedLocales,

      localizationsDelegates:
      context.localizationDelegates,

      theme: AppTheme.theme,

      navigatorKey: navigatorKey,

      scaffoldMessengerKey: scaffoldMessengerKey,

      // Visitante lembrado abre direto na câmera, com a Home por baixo: em
      // emergência, cada toque a menos conta.
      home: Supabase.instance.client.auth.currentSession != null
          ? const HomePage()
          : GuestMode.isActive
          ? const HomePage(openCameraOnStart: true)
          : const LoginPage(),
    );
  }
}