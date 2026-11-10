/// Endereços de sites externos que o app abre no navegador.
///
/// Ficam aqui para trocar o link sem procurar pelas telas. Os links são
/// abertos como estão, sem parâmetros: nada do usuário (nem a localização)
/// vai junto.
class ExternalLinks {

  const ExternalLinks._();

  /// SoroJá: mostra os hospitais com soro antiveneno mais próximos. Site
  /// independente, com dados do Ministério da Saúde.
  static const String soroJa = 'https://soroja.com.br/';
}
