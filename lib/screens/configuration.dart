import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:easy_localization/easy_localization.dart';
import '../services/guest_mode.dart';
import '../services/nearby_alert_service.dart';
import 'history.dart';
import 'login.dart';
import '../theme/app_theme.dart';

class ConfigurationPage extends StatefulWidget {
  const ConfigurationPage({super.key});

  @override
  State<ConfigurationPage> createState() =>
      _ConfigurationPageState();
}

class _ConfigurationPageState
    extends State<ConfigurationPage> {

  final user =
      Supabase.instance.client.auth.currentUser;

  // Fica no banco, não no aparelho: quem decide se o push sai é o servidor.
  bool nearbyAlertsEnabled = true;
  bool savingNearbyAlerts = false;
  bool showConfidence = true;
  bool autoFlash = false;

  @override
  void initState() {
    super.initState();
    loadSettings();

    // Alertas são da conta: o visitante nem vê a opção.
    if (!GuestMode.isActive) loadNearbyAlerts();
  }

  Future<void> loadNearbyAlerts() async {

    try {
      final enabled = await NearbyAlertService.instance.isEnabled();

      if (!mounted) return;

      setState(() {
        nearbyAlertsEnabled = enabled;
      });
    } catch (e) {
      debugPrint('loadNearbyAlerts: $e');
    }
  }

  Future<void> toggleNearbyAlerts(bool value) async {

    setState(() {
      nearbyAlertsEnabled = value;
      savingNearbyAlerts = true;
    });

    String mensagem;

    try {
      final notificacoesLiberadas =
          await NearbyAlertService.instance.setEnabled(value);

      mensagem = notificacoesLiberadas
          ? "preferences_saved".tr()
          : "nearby_alerts_permission_denied".tr();
    } catch (e) {
      debugPrint('toggleNearbyAlerts: $e');

      mensagem = "nearby_alerts_save_error".tr();

      if (mounted) {
        setState(() {
          nearbyAlertsEnabled = !value;
        });
      }
    }

    if (!mounted) return;

    setState(() {
      savingNearbyAlerts = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> loadSettings() async {

    final prefs =
    await SharedPreferences.getInstance();

    setState(() {

      showConfidence =
          prefs.getBool(
            'showConfidence',
          ) ??
              true;

      autoFlash =
          prefs.getBool(
            'autoFlash',
          ) ??
              false;
    });
  }

  Future<void> saveSetting(
      String key,
      bool value,
      ) async {

    final prefs =
    await SharedPreferences.getInstance();

    await prefs.setBool(key, value);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "preferences_saved".tr(),
        ),

        duration:
        const Duration(seconds: 2),
      ),
    );
  }

  Future<void> resetTutorial() async {

    final prefs =
    await SharedPreferences.getInstance();

    await prefs.setBool(
      'naoMostrarTutorial',
      false,
    );

    // O cartão de dicas do histórico volta junto com o tutorial da câmera.
    await prefs.setBool(
      HistoryPage.tutorialDismissedKey,
      false,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "tutorial_reset".tr(),
        ),
      ),
    );
  }

  Future<void> showLanguageDialog() async {

    final selected = await showDialog<Locale>(

      context: context,

      builder: (dialogContext) {

        return AlertDialog(

          title: Text(
            "language".tr(),
          ),

          content: Column(

            mainAxisSize: MainAxisSize.min,

            children: [

              RadioListTile<Locale>(

                value: const Locale('pt', 'BR'),

                groupValue: context.locale,

                title: const Text('Português'),

                onChanged: (value) {
                  Navigator.pop(dialogContext, value);
                },
              ),

              RadioListTile<Locale>(

                value: const Locale('en', 'US'),

                groupValue: context.locale,

                title: const Text('English'),

                onChanged: (value) {
                  Navigator.pop(dialogContext, value);
                },
              ),
            ],
          ),
        );
      },
    );

    if (selected == null || selected == context.locale) return;

    await context.setLocale(selected);

    await NearbyAlertService.instance.updateLanguage(selected.languageCode);

    if (!mounted) return;

    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          selected.languageCode == 'pt'
              ? "language_changed_pt".tr()
              : "language_changed_en".tr(),
        ),

        duration:
        const Duration(seconds: 2),
      ),
    );
  }

  Future<void> confirmLogout() async {

    final bool? confirmed =
    await showDialog<bool>(

      context: context,

      builder: (dialogContext) {

        return AlertDialog(

          title: Text(
            "logout_confirm_title".tr(),
          ),

          content: Text(
            "logout_confirm_text".tr(),
          ),

          actions: [

            TextButton(

              onPressed: () {
                Navigator.pop(dialogContext, false);
              },

              child: Text("cancel".tr()),
            ),

            ElevatedButton(

              style:
              ElevatedButton.styleFrom(

                backgroundColor:
                Colors.red,
              ),

              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: Text(

                "logout".tr(),

                style: const TextStyle(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    if (!mounted) return;

    await logout();
  }

  // A volta para o login acontece em main.dart, que ouve o `signedOut` do
  // Supabase. Navegar daqui também abriria a tela de login duas vezes.
  Future<void> logout() async {

    // Antes do signOut, enquanto ainda há sessão: este aparelho para de
    // receber os alertas da conta que está saindo.
    await NearbyAlertService.instance.unregisterDevice();

    await Supabase.instance.client.auth
        .signOut();
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(

        backgroundColor: Colors.transparent,

        elevation: 0,

        centerTitle: true,

        title: Text(
          "settings".tr(),
        ),
      ),

      body: SingleChildScrollView(

        padding: const EdgeInsets.all(AppSpacing.lg),

        child: Column(

          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [

            buildSectionTitle(
              "account".tr(),
            ),

            buildCard(

              child: Column(

                children: [

                  if (GuestMode.isActive)
                    ListTile(

                      leading:
                      const Icon(Icons.person_outline),

                      title: Text(
                        "guest_account_title".tr(),
                      ),

                      subtitle: Text(
                        "guest_account_subtitle".tr(),
                      ),
                    )
                  else
                  ListTile(

                    leading:
                    const Icon(Icons.person),

                    title: Text(
                      user?.userMetadata?['nome']
                          ??
                          "user".tr(),
                    ),

                    subtitle: Text(
                      user?.email ??
                          "no_email".tr(),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            buildSectionTitle(
              "preferences".tr(),
            ),

            buildCard(

              child: Column(

                children: [

                  if (!GuestMode.isActive) ...[
                  SwitchListTile(

                    value:
                    nearbyAlertsEnabled,

                    title: Text(
                      "nearby_alerts_toggle"
                          .tr(),
                    ),

                    subtitle: Text(
                      "nearby_alerts_toggle_subtitle"
                          .tr(),
                    ),

                    onChanged: savingNearbyAlerts
                        ? null
                        : toggleNearbyAlerts,
                  ),

                  const Divider(),
                  ],

                  ListTile(

                    leading:
                    const Icon(Icons.refresh),

                    title: Text(
                      "show_tutorial_again"
                          .tr(),
                    ),

                    onTap: resetTutorial,
                  ),

                  const Divider(),

                  ListTile(

                    leading:
                    const Icon(Icons.language),

                    title: Text(
                      "language".tr(),
                    ),

                    subtitle: Text(
                      context.locale.languageCode == 'pt'
                          ? 'Português'
                          : 'English',
                    ),

                    onTap: showLanguageDialog,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            buildSectionTitle(
              "ai".tr(),
            ),

            buildCard(

              child: Column(

                children: [

                  SwitchListTile(

                    value: showConfidence,

                    title: Text(
                      "show_ai_confidence"
                          .tr(),
                    ),

                    subtitle: Text(
                      "show_accuracy_percentage"
                          .tr(),
                    ),

                    onChanged: (value) {

                      setState(() {
                        showConfidence = value;
                      });

                      saveSetting(
                        'showConfidence',
                        value,
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            buildSectionTitle(
              "camera".tr(),
            ),

            buildCard(

              child: Column(

                children: [

                  SwitchListTile(

                    value: autoFlash,

                    title: Text(
                      "automatic_flash".tr(),
                    ),

                    onChanged: (value) {

                      setState(() {
                        autoFlash = value;
                      });

                      saveSetting(
                        'autoFlash',
                        value,
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            buildSectionTitle(
              "about".tr(),
            ),

            buildCard(

              child: Column(

                children: const [

                  ListTile(

                    leading:
                    Icon(Icons.info_outline),

                    title:
                    Text('Ophidia'),

                    subtitle:
                    Text('Version 1.0.0'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            SizedBox(

              width: double.infinity,

              // Visitante não tem do que sair: no lugar de "Sair", o
              // caminho para criar a conta ou entrar numa existente.
              child: GuestMode.isActive
                  ? Semantics(
                button: true,
                label: "guest_create_account_semantics".tr(),
                onTap: () => leaveGuestModeToLogin(context),
                excludeSemantics: true,
                child: ElevatedButton.icon(
                  onPressed: () => leaveGuestModeToLogin(context),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: Text(
                    "guest_create_account_or_login".tr(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              )
                  : ElevatedButton.icon(

                style:
                ElevatedButton.styleFrom(

                  backgroundColor:
                  AppColors.danger,
                ),

                onPressed: confirmLogout,

                icon: const Icon(
                  Icons.logout,
                ),

                label: Text(

                  "logout".tr(),

                  style: const TextStyle(
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSectionTitle(String title) {

    return Padding(

      padding:
      const EdgeInsets.only(bottom: AppSpacing.sm),

      child: Text(
        title,

        style: AppTextStyles.sectionTitle,
      ),
    );
  }

  Widget buildCard({
    required Widget child,
  }) {

    return Container(

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius:
        BorderRadius.circular(20),
      ),

      child: child,
    );
  }
}