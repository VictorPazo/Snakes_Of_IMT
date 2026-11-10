import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;

/// Como terminou uma gravação na galeria. A tela traduz com [messageKey].
enum GallerySaveResult {
  saved,
  noInternet,
  downloadFailed,
  accessDenied,
  failed;

  String get messageKey => switch (this) {
        GallerySaveResult.saved => 'gallery_saved',
        GallerySaveResult.noInternet => 'gallery_no_internet',
        GallerySaveResult.downloadFailed => 'gallery_download_error',
        GallerySaveResult.accessDenied => 'gallery_permission_denied',
        GallerySaveResult.failed => 'gallery_save_error',
      };
}

/// Grava fotos num álbum "OphidIA": Fotos no iPhone, galeria no Android.
///
/// Do Android 10 em diante o `gal` grava pelo MediaStore, sem permissão
/// nenhuma. Só o Android 9 e anteriores e o iPhone mostram o pedido, e ele
/// aparece uma vez: quem negou recebe o aviso, não um novo pedido.
class GalleryService {

  const GalleryService._();

  static const String album = 'OphidIA';

  /// A foto que acabou de ser tirada, ainda no aparelho.
  static Future<GallerySaveResult> saveFile(String path) async {
    return _guard(() => Gal.putImage(path, album: album));
  }

  /// Uma foto do Storage, como as do histórico. [baseName] vira o nome do
  /// arquivo, com data e hora no fim para duas fotos da mesma espécie não
  /// disputarem o nome. A extensão quem põe é o `gal`, pelo formato real.
  static Future<GallerySaveResult> saveFromUrl(
      String url, {
        required String baseName,
      }) async {

    final http.Response response;
    try {
      response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 20));
    } on SocketException {
      return GallerySaveResult.noInternet;
    } on TimeoutException {
      return GallerySaveResult.noInternet;
    } on http.ClientException {
      return GallerySaveResult.noInternet;
    } catch (e) {
      debugPrint('GalleryService.saveFromUrl: $e');
      return GallerySaveResult.downloadFailed;
    }

    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      debugPrint('GalleryService.saveFromUrl: HTTP ${response.statusCode}');
      return GallerySaveResult.downloadFailed;
    }

    return _guard(() => Gal.putImageBytes(
          response.bodyBytes,
          album: album,
          name: fileName(baseName, DateTime.now()),
        ));
  }

  /// "Bothrops jararaca" + instante → "Bothrops_jararaca_20261110_153012".
  static String fileName(String baseName, DateTime when) {
    final limpo = baseName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    String dois(int n) => n.toString().padLeft(2, '0');
    final carimbo = '${when.year}${dois(when.month)}${dois(when.day)}_'
        '${dois(when.hour)}${dois(when.minute)}${dois(when.second)}';

    return '${limpo.isEmpty ? 'OphidIA' : limpo}_$carimbo';
  }

  static Future<GallerySaveResult> _guard(Future<void> Function() save) async {
    try {
      if (!await Gal.hasAccess(toAlbum: true) &&
          !await Gal.requestAccess(toAlbum: true)) {
        return GallerySaveResult.accessDenied;
      }

      await save();
      return GallerySaveResult.saved;
    } on GalException catch (e) {
      debugPrint('GalleryService: ${e.type}');
      return e.type == GalExceptionType.accessDenied
          ? GallerySaveResult.accessDenied
          : GallerySaveResult.failed;
    } catch (e) {
      debugPrint('GalleryService: $e');
      return GallerySaveResult.failed;
    }
  }
}
