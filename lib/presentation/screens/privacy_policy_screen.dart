import 'package:flutter/material.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(title: l10n.privacyPolicy),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _getContent(locale)
                        .map(
                          (section) => PolicySection(
                            title: section['title']!,
                            content: section['content']!,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, String>> _getContent(String locale) {
    switch (locale) {
      case 'pt':
        return _contentPt;
      case 'es':
        return _contentEs;
      default:
        return _contentEn;
    }
  }

  static final List<Map<String, String>> _contentEn = [
    {
      'title': 'Introduction',
      'content': 'BoardPocket is local-first: your collection lives on your device, with no account and no BoardPocket server. This policy explains what stays on the device and the one optional feature that uses the network.',
    },
    {
      'title': 'Data Stored on Your Device',
      'content': 'The app stores only what you enter:\n\n• Game collection data (titles, players, play time, categories, covers)\n• Wishlist information\n• Play session records (wins/losses, dates)\n• Your preferences (theme and language)',
    },
    {
      'title': 'How Your Data Is Used',
      'content': 'Your data is used exclusively on the device for:\n\n• Managing your board game collection\n• Tracking play sessions and statistics\n• Providing randomizer features\n• Enabling data backup and restore through files you export',
    },
    {
      'title': 'Network Use: Cover Search and Barcode Lookup',
      'content': 'BoardPocket has no account, no analytics and no telemetry, and it never uploads your collection. The only network use is optional: when you tap to search for a game cover, the game name you typed is sent to free public image sources (such as Wikimedia Commons) to find cover images, and the chosen image is loaded from its source. When you scan or type a box barcode, only that code is sent to Open Products Facts to identify the game; the camera image itself never leaves the device. If you never use cover search or the barcode scanner, the app makes no network requests. Links to stores open in your browser only when you tap them.',
    },
    {
      'title': 'Data Storage and Backup',
      'content': 'Your personal data (games, wishlists, play sessions) is stored locally on your device. Backups are JSON files you export and keep wherever you choose; importing a backup replaces the current collection on the device.',
    },
    {
      'title': 'Your Rights',
      'content': 'You can:\n\n• Access your personal data directly in the app\n• Export your data in JSON format at any time\n• Delete individual games and wishlist items in the app\n• Remove everything by clearing the app data or uninstalling the app',
    },
    {
      'title': 'Contact',
      'content': "If you have questions about this Privacy Policy, please contact us through the app's support channels.",
    },
    {'title': 'Last Updated', 'content': 'December 2026'},
  ];

  static final List<Map<String, String>> _contentPt = [
    {
      'title': 'Introdução',
      'content': 'O BoardPocket é local-first: sua coleção vive no seu aparelho, sem conta e sem servidor do BoardPocket. Esta política explica o que fica no aparelho e o único recurso opcional que usa a rede.',
    },
    {
      'title': 'Dados Guardados no Seu Aparelho',
      'content': 'O aplicativo guarda apenas o que você cadastra:\n\n• Dados da coleção de jogos (títulos, jogadores, tempo de jogo, categorias, capas)\n• Informações da lista de desejos\n• Registros de sessões de jogo (vitórias/derrotas, datas)\n• Suas preferências (tema e idioma)',
    },
    {
      'title': 'Como Seus Dados São Usados',
      'content': 'Seus dados são usados exclusivamente no aparelho para:\n\n• Gerenciar sua coleção de jogos de tabuleiro\n• Acompanhar sessões de jogo e estatísticas\n• Fornecer funcionalidades de sorteio\n• Permitir backup e restauração por arquivos que você exporta',
    },
    {
      'title': 'Uso de Rede: Busca de Capas e Código de Barras',
      'content': 'O BoardPocket não tem conta, analytics nem telemetria, e nunca envia sua coleção para servidores. O único uso de rede é opcional: ao tocar para buscar a capa de um jogo, o nome digitado é enviado a fontes públicas e gratuitas de imagem (como a Wikimedia Commons) para encontrar capas, e a imagem escolhida é carregada da sua origem. Ao escanear ou digitar o código de barras da caixa, apenas esse código é enviado ao Open Products Facts para identificar o jogo; a imagem da câmera nunca sai do aparelho. Se você nunca usar a busca de capas nem o leitor de código de barras, o aplicativo não faz requisições de rede. Links de lojas abrem no seu navegador só quando você toca neles.',
    },
    {
      'title': 'Armazenamento e Backup',
      'content': 'Seus dados pessoais (jogos, listas de desejos, sessões de jogo) ficam armazenados localmente no seu aparelho. Backups são arquivos JSON que você exporta e guarda onde quiser; importar um backup substitui a coleção atual do aparelho.',
    },
    {
      'title': 'Seus Direitos',
      'content': 'Você pode:\n\n• Acessar seus dados pessoais direto no aplicativo\n• Exportar seus dados em formato JSON a qualquer momento\n• Excluir jogos e itens da lista de desejos individualmente no aplicativo\n• Remover tudo limpando os dados do aplicativo ou desinstalando-o',
    },
    {
      'title': 'Contato',
      'content': 'Se você tiver dúvidas sobre esta Política de Privacidade, entre em contato conosco através dos canais de suporte do aplicativo.',
    },
    {'title': 'Última Atualização', 'content': 'Dezembro de 2026'},
  ];

  static final List<Map<String, String>> _contentEs = [
    {
      'title': 'Introducción',
      'content': 'BoardPocket es local-first: tu colección vive en tu dispositivo, sin cuenta y sin servidor de BoardPocket. Esta política explica qué queda en el dispositivo y la única función opcional que usa la red.',
    },
    {
      'title': 'Datos Guardados en Tu Dispositivo',
      'content': 'La aplicación guarda solo lo que tú registras:\n\n• Datos de tu colección de juegos (títulos, jugadores, tiempo de juego, categorías, portadas)\n• Información de la lista de deseos\n• Registros de sesiones de juego (victorias/derrotas, fechas)\n• Tus preferencias (tema e idioma)',
    },
    {
      'title': 'Cómo Se Usan Tus Datos',
      'content': 'Tus datos se usan exclusivamente en el dispositivo para:\n\n• Gestionar tu colección de juegos de mesa\n• Seguir sesiones de juego y estadísticas\n• Proporcionar funciones de aleatorización\n• Permitir respaldo y restauración mediante archivos que tú exportas',
    },
    {
      'title': 'Uso de Red: Búsqueda de Portadas y Código de Barras',
      'content': 'BoardPocket no tiene cuenta, analytics ni telemetría, y nunca sube tu colección a servidores. El único uso de red es opcional: al tocar para buscar la portada de un juego, el nombre escrito se envía a fuentes públicas y gratuitas de imágenes (como Wikimedia Commons) para encontrar portadas, y la imagen elegida se carga desde su origen. Al escanear o escribir el código de barras de la caja, solo ese código se envía a Open Products Facts para identificar el juego; la imagen de la cámara nunca sale del dispositivo. Si nunca usas la búsqueda de portadas ni el lector de código de barras, la aplicación no hace solicitudes de red. Los enlaces a tiendas se abren en tu navegador solo cuando los tocas.',
    },
    {
      'title': 'Almacenamiento y Respaldo',
      'content': 'Tus datos personales (juegos, listas de deseos, sesiones de juego) se almacenan localmente en tu dispositivo. Los respaldos son archivos JSON que exportas y guardas donde quieras; importar un respaldo reemplaza la colección actual del dispositivo.',
    },
    {
      'title': 'Tus Derechos',
      'content': 'Puedes:\n\n• Acceder a tus datos personales directamente en la aplicación\n• Exportar tus datos en formato JSON en cualquier momento\n• Eliminar juegos y elementos de la lista de deseos individualmente en la aplicación\n• Eliminar todo borrando los datos de la aplicación o desinstalándola',
    },
    {
      'title': 'Contacto',
      'content': 'Si tienes preguntas sobre esta Política de Privacidad, contáctanos a través de los canales de soporte de la aplicación.',
    },
    {'title': 'Última Actualización', 'content': 'Diciembre de 2026'},
  ];
}
