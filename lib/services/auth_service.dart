import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/password_rules.dart';

class AuthService {

  final supabase = Supabase.instance.client;

  // A regra vive em PasswordRules para o formulário de cadastro mostrar ao
  // vivo exatamente o que este serviço vai cobrar. Antes eram duas regras
  // diferentes, e a tela aceitava senha que o serviço recusava.
  bool senhaForte(String senha) => PasswordRules.isStrong(senha);

  /// Devolve null quando deu certo, ou a mensagem de erro já traduzida para
  /// o idioma do app, pronta para o SnackBar.
  Future<String?> cadastrarUsuario({
    required String nome,
    required String email,
    required String senha,
    required String estado,
    required String cidade,
  }) async {

    try {
      if (!senhaForte(senha)) {
        // O formulário já mostra os requisitos ao vivo e bloqueia o envio;
        // isto só protege quem chamar o serviço por outro caminho.
        return 'register_error_weak_password'.tr();
      }

      final existente = await supabase
          .from('profiles')
          .select('id')
          .eq('mail', email.trim().toLowerCase())
          .maybeSingle();

      if (existente != null) {
        return 'register_error_email_taken'.tr();
      }

      final AuthResponse response =
      await supabase.auth.signUp(
        email: email.trim(),
        password: senha,
        data: {
          'nome': nome.trim(),
          'estado': estado,
          'cidade': cidade,
        },
      );

      final user = response.user;

      if (user == null) {
        return 'register_error_generic'.tr();
      }

      return null;

    } on AuthRetryableFetchException {
      return 'register_error_network'.tr();
    } on AuthException catch (e) {
      debugPrint('cadastrarUsuario: ${e.code} ${e.message}');
      return _mensagemDoErroDeCadastro(e).tr();
    } on SocketException {
      return 'register_error_network'.tr();
    } on http.ClientException {
      return 'register_error_network'.tr();
    } catch (e) {
      debugPrint('cadastrarUsuario: $e');
      return 'register_error_unexpected'.tr();
    }

  }

  // O Supabase manda um `code` estável na maioria dos erros. A mensagem em
  // inglês fica de reserva para versões que ainda não mandam o código.
  String _mensagemDoErroDeCadastro(AuthException e) {

    switch (e.code) {
      case 'user_already_exists':
      case 'email_exists':
        return 'register_error_email_taken';
      case 'email_address_invalid':
        return 'register_error_invalid_email';
      case 'weak_password':
        return 'register_error_weak_password';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'register_error_rate_limit';
      case 'signup_disabled':
        return 'register_error_signup_disabled';
    }

    switch (e.message) {
      case 'User already registered':
        return 'register_error_email_taken';
    }

    return 'register_error_generic';
  }

  Future<String?> login({
    required String email,
    required String senha,
  }) async {

    try {
      await supabase.auth.signInWithPassword(
        email: email,
        password: senha,
      );

      return null;

    } catch (e) {

      if (e is AuthException) {

        switch (e.message) {

          case 'Invalid login credentials':
            return 'Email ou senha inválidos';

          case 'Email not confirmed':
            return 'Confirme seu email antes de entrar';

          default:
            return 'Erro de autenticação';
        }
      }

      return 'Erro inesperado! Será implementado em atualizações futuras';
    }
  }

}