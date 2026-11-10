import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Cartão que o visitante vê no lugar do que exige conta (mapa comunitário,
/// histórico): explica o motivo e oferece "Criar conta / Entrar".
///
/// Quem navega é a tela, pelo [onCreateAccount]: um componente de tema não
/// deve importar a tela de login.
class GuestAccountPrompt extends StatelessWidget {

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onCreateAccount;

  const GuestAccountPrompt({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onCreateAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.onBackgroundMuted),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.onBackground,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.onBackgroundMuted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: Semantics(
              button: true,
              label: "guest_create_account_semantics".tr(),
              onTap: onCreateAccount,
              excludeSemantics: true,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.onBackground,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.all(AppSpacing.md),
                ),
                onPressed: onCreateAccount,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: Text("guest_create_account_or_login".tr()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
