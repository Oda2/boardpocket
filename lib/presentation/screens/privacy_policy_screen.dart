import 'package:material_ui/material_ui.dart';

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
      'content': 'BoardPocket is local-first: your collection lives on your device, with no account and no BoardPocket server. This policy explains what stays on the device and the specific features that do use the network.',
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
      'title': 'Network Use: Covers, Barcode, Tutorials and Fonts',
      'content': "BoardPocket has no account, no analytics and no telemetry, and it never uploads your collection. The catalog (names, descriptions, rules) is bundled and works offline, but cover images are loaded from the third-party hosts that serve them (for example the BoardGameGeek image CDN), and a larger cover may be looked up by title in The Board Game Database. If you search for a cover yourself, the name you typed goes to public image sources (Openverse, Wikimedia Commons, Wikipedia). When you scan or type a box barcode, only that code is sent to Open Products Facts; the camera image never leaves the device. Photos of cards taken in the Score Keeper are read on the device by Google ML Kit text recognition and are never uploaded. When you open the Tutorial tab for a game, the app requests public YouTube search results for that game's title in your app language to show video suggestions; YouTube sees your IP address, the game title and your language, and no account or API key is used; in the web version the same search goes through a public Invidious instance instead, because browsers block the direct request, and that instance sees the same data. Tapping a video opens it in the YouTube app or a browser tab. Typefaces are fetched from Google Fonts and cached. Store links open in your browser only when you tap them.",
    },
    {
      'title': 'AI Assistant Tab',
      'content': "The AI tab only hands a question off to third-party assistants (Gemini, ChatGPT, Claude and DeepSeek). BoardPocket has no embedded AI chat and no API keys, and BoardPocket itself never sends the prompt to any AI provider. On mobile, the app checks locally which of those apps are installed (Android checks package visibility only for those four apps and iOS only queries their URL schemes); this installed-app check stays on your device and is not sent anywhere. On the web, or when none of the apps is installed, choosing an assistant opens its website. The suggested prompt is copied to your clipboard and, for ChatGPT and Claude, may be included in the link so the assistant can pre-fill its message box; Gemini and DeepSeek expect you to paste the copied prompt. Once the assistant opens, the prompt and anything you share are handled by that provider under its own privacy policy.",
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
      'content': 'O BoardPocket é local-first: sua coleção vive no seu aparelho, sem conta e sem servidor do BoardPocket. Esta política explica o que fica no aparelho e os recursos específicos que usam a rede.',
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
      'title': 'Uso de Rede: Capas, Código de Barras, Tutoriais e Fontes',
      'content': 'O BoardPocket não tem conta, analytics nem telemetria, e nunca envia sua coleção para servidores. O catálogo (nomes, descrições e regras) vem no aplicativo e funciona offline, mas as imagens de capa são carregadas dos hosts de terceiros que as servem (por exemplo o CDN de imagens do BoardGameGeek), e uma capa maior pode ser buscada pelo título no The Board Game Database. Se você buscar uma capa manualmente, o nome digitado vai a fontes públicas de imagem (Openverse, Wikimedia Commons, Wikipedia). Ao escanear ou digitar o código de barras da caixa, apenas esse código é enviado ao Open Products Facts; a imagem da câmera nunca sai do aparelho. Fotos de cartas tiradas no Placar são lidas no aparelho pelo reconhecimento de texto do Google ML Kit e nunca são enviadas. Ao abrir a aba Tutorial de um jogo, o app solicita resultados públicos de busca do YouTube pelo título do jogo no idioma do aplicativo para exibir sugestões de vídeos; o YouTube vê seu endereço IP, o título do jogo e o idioma, sem conta nem chave de API; na versão web a mesma busca passa por uma instância pública do Invidious, porque o navegador bloqueia a solicitação direta, e essa instância vê os mesmos dados. Tocar em um vídeo o abre no app do YouTube ou em uma aba do navegador. As fontes tipográficas são baixadas do Google Fonts e guardadas em cache. Links de lojas abrem no seu navegador só quando você toca neles.',
    },
    {
      'title': 'Aba de IA',
      'content': 'A aba de IA apenas encaminha uma pergunta para assistentes de terceiros (Gemini, ChatGPT, Claude e DeepSeek). O BoardPocket não tem chat de IA embutido nem chaves de API, e o próprio BoardPocket nunca envia o prompt a nenhum provedor de IA. No celular, o app verifica localmente quais desses apps estão instalados (o Android consulta a visibilidade de pacotes apenas desses quatro apps e o iOS consulta apenas os esquemas de URL deles); essa verificação fica no seu aparelho e não é enviada a lugar nenhum. Na web, ou quando nenhum desses apps está instalado, escolher um assistente abre o site dele. O prompt sugerido é copiado para a área de transferência e, no ChatGPT e no Claude, pode ir no link para o assistente preencher a caixa de mensagem; Gemini e DeepSeek esperam que você cole o prompt copiado. Depois que o assistente abre, o prompt e o que mais você compartilhar são tratados por esse provedor conforme a política de privacidade dele.',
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
      'content': 'BoardPocket es local-first: tu colección vive en tu dispositivo, sin cuenta y sin servidor de BoardPocket. Esta política explica qué queda en el dispositivo y las funciones específicas que sí usan la red.',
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
      'title': 'Uso de Red: Portadas, Código de Barras, Tutoriales y Fuentes',
      'content': 'BoardPocket no tiene cuenta, analytics ni telemetría, y nunca sube tu colección a servidores. El catálogo (nombres, descripciones y reglas) viene en la aplicación y funciona sin conexión, pero las imágenes de portada se cargan desde los hosts de terceros que las sirven (por ejemplo el CDN de imágenes de BoardGameGeek), y una portada mayor puede buscarse por título en The Board Game Database. Si buscas una portada manualmente, el nombre escrito va a fuentes públicas de imágenes (Openverse, Wikimedia Commons, Wikipedia). Al escanear o escribir el código de barras de la caja, solo ese código se envía a Open Products Facts; la imagen de la cámara nunca sale del dispositivo. Las fotos de cartas tomadas en el Marcador se leen en el dispositivo con el reconocimiento de texto de Google ML Kit y nunca se suben. Al abrir la pestaña Tutorial de un juego, la app solicita resultados públicos de búsqueda de YouTube para el título del juego en el idioma de la aplicación para mostrar sugerencias de videos; YouTube ve tu dirección IP, el título del juego y tu idioma, sin cuenta ni clave de API; en la versión web la misma búsqueda pasa por una instancia pública de Invidious, porque el navegador bloquea la solicitud directa, y esa instancia ve los mismos datos. Tocar un video lo abre en la app de YouTube o en una pestaña del navegador. Las tipografías se descargan de Google Fonts y quedan en caché. Los enlaces a tiendas se abren en tu navegador solo cuando los tocas.',
    },
    {
      'title': 'Pestaña de IA',
      'content': 'La pestaña de IA solo pasa una pregunta a asistentes de terceros (Gemini, ChatGPT, Claude y DeepSeek). BoardPocket no incluye un chat de IA ni claves de API, y BoardPocket nunca envía el texto a ningún proveedor de IA. En el móvil, la app comprueba localmente cuáles de esas apps están instaladas (Android consulta la visibilidad de paquetes solo para esas cuatro apps e iOS solo consulta sus esquemas de URL); esa comprobación se queda en tu dispositivo y no se envía a ningún lugar. En la web, o cuando no hay ninguna de esas apps instalada, elegir un asistente abre su sitio web. El texto sugerido se copia al portapapeles y, en ChatGPT y Claude, puede incluirse en el enlace para que el asistente rellene la caja de mensaje; Gemini y DeepSeek esperan que pegues el texto copiado. Cuando se abre el asistente, el texto y lo que compartas con él se gestionan según la política de privacidad de ese proveedor.',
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
