import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'cover_storage_service.dart';

/// Visual styles available for generated person avatars.
enum PersonAvatarStyle { person, anime, robohash }

/// Gender used by the local avatar generator. Names it cannot classify
/// fall back to a random choice so every person still gets a face.
enum AvatarGender { female, male }

/// Helpers for person avatars: local name-based generated portraits
/// (person or anime style with a gender guess) and the classic
/// Robohash service. Generated/downloaded bytes are persisted once so
/// avatars work offline and travel in JSON backups; a data URI / URL
/// fallback keeps the avatar visible if persistence is unavailable.
class PersonAvatarService {
  static const String robohashBase = 'https://robohash.org/';

  static const Set<String> _femaleNames = {
    'ana',
    'maria',
    'julia',
    'juliana',
    'beatriz',
    'bia',
    'carla',
    'carolina',
    'catarina',
    'clara',
    'cleo',
    'duda',
    'eduarda',
    'elisa',
    'eloisa',
    'emilia',
    'fernanda',
    'gabriela',
    'helena',
    'isabel',
    'isabela',
    'isabella',
    'joana',
    'josefa',
    'laura',
    'leticia',
    'luana',
    'luiza',
    'luisa',
    'manuela',
    'marcela',
    'margarida',
    'marina',
    'marta',
    'mary',
    'meire',
    'melissa',
    'michele',
    'milena',
    'monica',
    'natalia',
    'nicole',
    'patricia',
    'paula',
    'rafaela',
    'raquel',
    'rebeca',
    'renata',
    'roberta',
    'rosa',
    'sabrina',
    'samanta',
    'sara',
    'sophia',
    'sofia',
    'stephanie',
    'tatiana',
    'teresa',
    'valentina',
    'vanessa',
    'vera',
    'victoria',
    'vitoria',
    'yasmin',
    'alice',
    'alicia',
    'amanda',
    'amber',
    'amy',
    'andrea',
    'angela',
    'anna',
    'anne',
    'ashley',
    'barbara',
    'betty',
    'brenda',
    'brittany',
    'catherine',
    'charlotte',
    'cheryl',
    'christina',
    'cynthia',
    'deborah',
    'debra',
    'denise',
    'diana',
    'dorothy',
    'elizabeth',
    'emily',
    'emma',
    'evelyn',
    'frances',
    'gloria',
    'grace',
    'hannah',
    'heather',
    'helen',
    'irene',
    'jacqueline',
    'jane',
    'janet',
    'jean',
    'jennifer',
    'jessica',
    'joan',
    'judith',
    'karen',
    'katherine',
    'kathleen',
    'kelly',
    'kimberly',
    'lauren',
    'linda',
    'lisa',
    'lori',
    'louise',
    'lucia',
    'lucy',
    'madison',
    'margaret',
    'marie',
    'marilyn',
    'martha',
    'megan',
    'melanie',
    'michelle',
    'mildred',
    'nancy',
    'natalie',
    'norma',
    'olivia',
    'pamela',
    'peggy',
    'rachel',
    'rebecca',
    'rose',
    'ruth',
    'samantha',
    'sandra',
    'sarah',
    'sharon',
    'shirley',
    'susan',
    'theresa',
    'tiffany',
    'virginia',
    'wanda',
    'wendy',
    'zoe',
    'ines',
    'carmen',
    'miriam',
    'rut',
    'judite',
    'ester',
    'lia',
    'maya',
    'nina',
    'cora',
    'iris',
    'eva',
    'lara',
    'nathalia',
    'mayara',
    'taina',
    'thais',
    'priscila',
    'mirela',
    'stella',
    'estela',
    'lorena',
  };

  static const Set<String> _maleNames = {
    'joao',
    'jose',
    'pedro',
    'paulo',
    'lucas',
    'gabriel',
    'miguel',
    'rafael',
    'gustavo',
    'bruno',
    'carlos',
    'eduardo',
    'felipe',
    'fernando',
    'francisco',
    'guilherme',
    'henrique',
    'igor',
    'leonardo',
    'leo',
    'luis',
    'luiz',
    'marcos',
    'marcelo',
    'matheus',
    'mateus',
    'mauricio',
    'murilo',
    'nicolas',
    'otavio',
    'renato',
    'ricardo',
    'roberto',
    'rodrigo',
    'sergio',
    'thiago',
    'tiago',
    'vinicius',
    'wesley',
    'william',
    'antonio',
    'anderson',
    'alex',
    'alexandre',
    'andre',
    'arthur',
    'augusto',
    'bento',
    'bernardo',
    'caio',
    'cesar',
    'daniel',
    'davi',
    'david',
    'diego',
    'diogo',
    'domingos',
    'douglas',
    'enzo',
    'eric',
    'fabio',
    'fabiano',
    'geraldo',
    'gilberto',
    'giovanni',
    'heitor',
    'hugo',
    'ivan',
    'jorge',
    'juan',
    'juliano',
    'junior',
    'kaio',
    'kauan',
    'lauro',
    'luan',
    'luciano',
    'manoel',
    'manuel',
    'marcio',
    'mario',
    'martin',
    'mauro',
    'nelson',
    'nicolau',
    'nino',
    'osvaldo',
    'pablo',
    'patrick',
    'raimundo',
    'raul',
    'reinaldo',
    'renan',
    'ronaldo',
    'rubens',
    'samuel',
    'sebastiao',
    'simao',
    'tadeu',
    'tarcisio',
    'valter',
    'vicente',
    'vitor',
    'wagner',
    'wallace',
    'washington',
    'yuri',
    'alan',
    'alberto',
    'alfredo',
    'allan',
    'arnaldo',
    'benicio',
    'breno',
    'calebe',
    'cassio',
    'celso',
    'claudio',
    'cristiano',
    'denis',
    'edson',
    'elias',
    'emanuel',
    'emerson',
    'estevam',
    'evandro',
    'everton',
    'flavio',
    'franco',
    'frederico',
    'gerson',
    'gilmar',
    'gregorio',
    'haroldo',
    'helio',
    'henry',
    'hercules',
    'humberto',
    'isaias',
    'israel',
    'jackson',
    'jair',
    'jefferson',
    'jeremias',
    'joaquim',
    'jonas',
    'jonathan',
    'josue',
    'julian',
    'julio',
    'kleber',
    'laercio',
    'lazaro',
    'leandro',
    'leonel',
    'lincoln',
    'maciel',
    'magno',
    'marcelino',
    'mariano',
    'marcus',
    'mateo',
    'max',
    'maxwell',
    'messias',
    'michael',
    'michel',
    'milton',
    'moises',
    'natan',
    'natanael',
    'neemias',
    'nestor',
    'nixon',
    'noah',
    'nolan',
    'octavio',
    'odair',
    'orlando',
    'oscar',
    'osmar',
    'otoniel',
    'ramon',
    'randall',
    'raphael',
    'reginaldo',
    'rene',
    'robson',
    'rodolfo',
    'rogerio',
    'romeu',
    'ruan',
    'salvador',
    'samir',
    'santiago',
    'saulo',
    'sebastian',
    'sidney',
    'silas',
    'simon',
    'solano',
    'stefano',
    'tomas',
    'valentim',
    'vanderlei',
    'vitorio',
    'waldemar',
    'willian',
    'wilson',
    'yago',
    'zacarias',
    'luca',
    'joshua',
    'nikita',
    'sasha',
    'elija',
    'nehemiah',
  };

  static const Set<String> _maleEndingAExceptions = {
    'luca',
    'andrea',
    'nikita',
    'sasha',
    'joshua',
    'elija',
    'nehemiah',
    'kuba',
    'barnaba',
    'jona',
    'noa',
    'isa',
  };

  static const Set<String> _femaleEndingOExceptions = {
    'cleo',
    'ingrid',
    'shiloh',
    'margo',
    'juno',
    'coco',
    'saoirse',
  };

  /// Best-effort gender guess from the first name. Returns `null` when
  /// the name is unknown so callers can choose randomly.
  static AvatarGender? guessGender(String name) {
    final normalized = _normalizeName(name);
    if (normalized.isEmpty) return null;
    final first = normalized.split(' ').first;
    if (_femaleNames.contains(first)) return AvatarGender.female;
    if (_maleNames.contains(first)) return AvatarGender.male;
    if (first.endsWith('a') && !_maleEndingAExceptions.contains(first)) {
      return AvatarGender.female;
    }
    if (first.endsWith('o') && !_femaleEndingOExceptions.contains(first)) {
      return AvatarGender.male;
    }
    return null;
  }

  /// Resolves the gender for [name], picking randomly when unknown.
  static AvatarGender resolveGender(String name, Random random) {
    return guessGender(name) ??
        (random.nextBool() ? AvatarGender.female : AvatarGender.male);
  }

  static String _normalizeName(String value) {
    final buffer = StringBuffer();
    for (final char in value.trim().toLowerCase().split('')) {
      buffer.write(_foldAccent[char] ?? char);
    }
    return buffer.toString().replaceAll(RegExp(r'[^a-z\s]'), '').trim();
  }

  static const Map<String, String> _foldAccent = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ç': 'c',
    'ñ': 'n',
  };

  static int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  /// Builds a new random Robohash avatar URL. [random] is injectable
  /// for deterministic tests.
  static String randomAvatarUrl({Random? random}) {
    final rng = random ?? Random.secure();
    final seed =
        '${rng.nextInt(0x7fffffff).toRadixString(36)}'
        '${rng.nextInt(0x7fffffff).toRadixString(36)}';
    return '$robohashBase${Uri.encodeComponent(seed)}'
        '?set=set3&size=160x160';
  }

  /// Fetches a fresh Robohash icon and persists it locally,
  /// returning the durable avatar value. On any fetch failure the
  /// URL itself is returned (previous behavior) instead of failing
  /// the whole action.
  static Future<String> randomAvatar({
    Random? random,
    http.Client? client,
    CoverStorageService? storage,
  }) async {
    final url = randomAvatarUrl(random: random);
    try {
      final response = await (client ?? http.Client())
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return url;
      }
      return await (storage ?? CoverStorageService()).persistAvatarBytes(
        response.bodyBytes,
      );
    } catch (_) {
      return url;
    }
  }

  /// Builds a deterministic PNG avatar from [name] in [style]. Person
  /// and anime styles use a gender guess from the name (random if
  /// unknown) and a colour palette derived from the name.
  static Uint8List generateAvatarPng({
    required String name,
    required PersonAvatarStyle style,
    AvatarGender? gender,
    int? seed,
  }) {
    final safeStyle = style == PersonAvatarStyle.robohash
        ? PersonAvatarStyle.person
        : style;
    final rng = Random(seed ?? _stableHash('$name|${safeStyle.name}'));
    final resolvedGender = gender ?? resolveGender(name, rng);
    final palette = _AvatarPalette.forName(name, rng);
    final canvas = img.Image(width: 512, height: 512, numChannels: 4);
    img.fillLinearGradient(
      canvas,
      x1: 0,
      y1: 0,
      x2: 0,
      y2: 511,
      colors: [palette.backgroundTop, palette.backgroundBottom],
    );
    img.fillCircle(
      canvas,
      x: 64,
      y: 88,
      radius: 132,
      color: _rgba(255, 255, 255, 24),
      antialias: true,
    );
    img.fillCircle(
      canvas,
      x: 454,
      y: 440,
      radius: 168,
      color: _rgba(255, 255, 255, 20),
      antialias: true,
    );
    if (safeStyle == PersonAvatarStyle.anime) {
      _drawAnime(canvas, palette, resolvedGender, rng);
    } else {
      _drawPerson(canvas, palette, resolvedGender, rng);
    }
    final resized = img.copyResize(
      canvas,
      width: 256,
      height: 256,
      interpolation: img.Interpolation.linear,
    );
    return img.encodePng(resized, level: 6);
  }

  static Future<String> generateAvatar({
    required String name,
    required PersonAvatarStyle style,
    Random? random,
    int? seed,
    CoverStorageService? storage,
    http.Client? client,
  }) async {
    if (style == PersonAvatarStyle.robohash) {
      return randomAvatar(random: random, client: client, storage: storage);
    }
    final bytes = generateAvatarPng(name: name, style: style, seed: seed);
    // Inline PNG keeps generated avatars self-contained and identical
    // on every platform (no disk permission or path dependency).
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  /// Default avatar assigned automatically when a person is added.
  static Future<String?> defaultAvatarForName(
    String name, {
    Random? random,
    CoverStorageService? storage,
  }) async {
    try {
      return await generateAvatar(
        name: name,
        style: PersonAvatarStyle.person,
        random: random,
        storage: storage,
      );
    } catch (_) {
      return null;
    }
  }

  static img.Color _rgba(int r, int g, int b, [int a = 255]) =>
      img.ColorRgba8(r, g, b, a);

  static void _drawPerson(
    img.Image canvas,
    _AvatarPalette p,
    AvatarGender gender,
    Random rng,
  ) {
    final skin = p.skin;
    final hair = p.hair;
    final shirt = p.shirt;
    final dark = _rgba(43, 34, 31);
    // Shoulders / shirt.
    img.fillRect(
      canvas,
      x1: 96,
      y1: 362,
      x2: 416,
      y2: 548,
      radius: 116,
      color: shirt,
    );
    // Neck.
    img.fillRect(
      canvas,
      x1: 228,
      y1: 310,
      x2: 284,
      y2: 392,
      radius: 26,
      color: p.skinShade,
    );
    // Back hair (long for women, short silhouette for men).
    if (gender == AvatarGender.female) {
      final long = rng.nextBool();
      if (long) {
        img.fillRect(
          canvas,
          x1: 132,
          y1: 156,
          x2: 380,
          y2: 436,
          radius: 112,
          color: hair,
        );
      } else {
        img.fillCircle(canvas, x: 256, y: 292, radius: 145, color: hair);
        // Bun / ponytail variant.
        if (rng.nextBool()) {
          img.fillCircle(canvas, x: 256, y: 82, radius: 48, color: hair);
        } else {
          img.fillCircle(canvas, x: 118, y: 270, radius: 42, color: hair);
        }
      }
    } else {
      img.fillCircle(canvas, x: 256, y: 208, radius: 132, color: hair);
    }
    // Ears.
    img.fillCircle(canvas, x: 145, y: 264, radius: 30, color: skin);
    img.fillCircle(canvas, x: 367, y: 264, radius: 30, color: skin);
    img.fillCircle(canvas, x: 149, y: 264, radius: 15, color: p.skinShade);
    img.fillCircle(canvas, x: 363, y: 264, radius: 15, color: p.skinShade);
    // Face.
    img.fillCircle(canvas, x: 256, y: 252, radius: 113, color: skin);
    // Front hair cap / fringe.
    if (gender == AvatarGender.female) {
      img.fillCircle(canvas, x: 256, y: 158, radius: 108, color: hair);
      img.fillCircle(canvas, x: 186, y: 212, radius: 64, color: hair);
      img.fillCircle(canvas, x: 326, y: 212, radius: 64, color: hair);
      // Expose the forehead shape cleanly.
      img.fillCircle(canvas, x: 256, y: 258, radius: 104, color: skin);
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(162, 196),
          img.Point(205, 154),
          img.Point(240, 188),
        ],
        color: hair,
      );
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(350, 196),
          img.Point(307, 154),
          img.Point(272, 188),
        ],
        color: hair,
      );
      if (rng.nextBool()) {
        img.fillCircle(
          canvas,
          x: 150,
          y: 332,
          radius: 11,
          color: _rgba(255, 215, 80),
        );
        img.fillCircle(
          canvas,
          x: 362,
          y: 332,
          radius: 11,
          color: _rgba(255, 215, 80),
        );
      }
    } else {
      img.fillCircle(canvas, x: 256, y: 160, radius: 110, color: hair);
      img.fillCircle(canvas, x: 256, y: 258, radius: 104, color: skin);
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(160, 214),
          img.Point(200, 142),
          img.Point(230, 196),
        ],
        color: hair,
      );
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(352, 214),
          img.Point(312, 142),
          img.Point(282, 196),
        ],
        color: hair,
      );
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(222, 150),
          img.Point(256, 112),
          img.Point(290, 150),
        ],
        color: hair,
      );
      if (rng.nextBool()) {
        img.fillRect(
          canvas,
          x1: 194,
          y1: 336,
          x2: 318,
          y2: 386,
          radius: 26,
          color: hair,
        );
      }
    }
    // Eyebrows.
    img.drawLine(
      canvas,
      x1: 190,
      y1: 222,
      x2: 230,
      y2: 215,
      color: hair,
      thickness: 7,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 282,
      y1: 215,
      x2: 322,
      y2: 222,
      color: hair,
      thickness: 7,
      antialias: true,
    );
    // Eyes.
    for (final x in const [214, 298]) {
      img.fillCircle(
        canvas,
        x: x,
        y: 258,
        radius: 17,
        color: _rgba(255, 255, 255),
      );
      img.fillCircle(canvas, x: x + 1, y: 259, radius: 10, color: dark);
      img.fillCircle(
        canvas,
        x: x - 4,
        y: 253,
        radius: 4,
        color: _rgba(255, 255, 255),
      );
    }
    if (rng.nextInt(5) == 0) {
      // Glasses.
      final frame = _rgba(35, 35, 45);
      img.drawCircle(
        canvas,
        x: 214,
        y: 258,
        radius: 30,
        color: frame,
        antialias: true,
      );
      img.drawCircle(
        canvas,
        x: 298,
        y: 258,
        radius: 30,
        color: frame,
        antialias: true,
      );
      img.drawLine(
        canvas,
        x1: 244,
        y1: 258,
        x2: 268,
        y2: 258,
        color: frame,
        thickness: 4,
      );
    }
    // Nose and mouth.
    img.drawLine(
      canvas,
      x1: 256,
      y1: 268,
      x2: 248,
      y2: 292,
      color: p.skinShade,
      thickness: 5,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 226,
      y1: 318,
      x2: 246,
      y2: 330,
      color: p.lip,
      thickness: 6,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 246,
      y1: 330,
      x2: 256,
      y2: 334,
      color: p.lip,
      thickness: 6,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 256,
      y1: 334,
      x2: 266,
      y2: 330,
      color: p.lip,
      thickness: 6,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 266,
      y1: 330,
      x2: 286,
      y2: 318,
      color: p.lip,
      thickness: 6,
      antialias: true,
    );
  }

  static void _drawAnime(
    img.Image canvas,
    _AvatarPalette p,
    AvatarGender gender,
    Random rng,
  ) {
    final skin = p.skin;
    final hair = p.hair;
    final shirt = p.shirt;
    final ink = _rgba(38, 30, 47);
    // Uniform / shoulders.
    img.fillRect(
      canvas,
      x1: 102,
      y1: 366,
      x2: 410,
      y2: 552,
      radius: 132,
      color: shirt,
    );
    img.fillPolygon(
      canvas,
      vertices: [
        img.Point(176, 394),
        img.Point(256, 462),
        img.Point(336, 394),
        img.Point(312, 366),
        img.Point(256, 414),
        img.Point(200, 366),
      ],
      color: _rgba(250, 250, 255),
    );
    img.fillRect(
      canvas,
      x1: 232,
      y1: 312,
      x2: 280,
      y2: 388,
      radius: 22,
      color: p.skinShade,
    );
    // Big expressive hair silhouette.
    if (gender == AvatarGender.female) {
      img.fillRect(
        canvas,
        x1: 126,
        y1: 148,
        x2: 386,
        y2: 452,
        radius: 122,
        color: hair,
      );
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(126, 266),
          img.Point(92, 360),
          img.Point(158, 330),
        ],
        color: hair,
      );
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(386, 266),
          img.Point(420, 360),
          img.Point(354, 330),
        ],
        color: hair,
      );
    } else {
      for (final spike in [
        [(150, 210), (96, 132), (196, 162)],
        [(190, 154), (168, 72), (246, 128)],
        [(242, 132), (262, 48), (306, 126)],
        [(300, 144), (366, 74), (360, 190)],
        [(346, 190), (426, 150), (382, 250)],
      ]) {
        img.fillPolygon(
          canvas,
          vertices: [for (final point in spike) img.Point(point.$1, point.$2)],
          color: hair,
        );
      }
    }
    // Ears and face.
    img.fillCircle(canvas, x: 148, y: 264, radius: 27, color: skin);
    img.fillCircle(canvas, x: 364, y: 264, radius: 27, color: skin);
    img.fillCircle(canvas, x: 256, y: 254, radius: 112, color: skin);
    // Hair cap with sharp bangs.
    img.fillCircle(canvas, x: 256, y: 150, radius: 108, color: hair);
    img.fillCircle(canvas, x: 256, y: 266, radius: 103, color: skin);
    for (final bang in [
      [(160, 206), (196, 164), (226, 198), (196, 194)],
      [(224, 198), (250, 148), (276, 196), (252, 186)],
      [(286, 196), (320, 156), (354, 214), (316, 196)],
    ]) {
      img.fillPolygon(
        canvas,
        vertices: [for (final point in bang) img.Point(point.$1, point.$2)],
        color: hair,
      );
    }
    if (rng.nextBool()) {
      img.fillPolygon(
        canvas,
        vertices: [
          img.Point(236, 128),
          img.Point(262, 118),
          img.Point(252, 170),
        ],
        color: _rgba(255, 255, 255, 90),
      );
    }
    // Blush.
    img.fillCircle(
      canvas,
      x: 190,
      y: 306,
      radius: 17,
      color: _rgba(255, 132, 150, 110),
      antialias: true,
    );
    img.fillCircle(
      canvas,
      x: 322,
      y: 306,
      radius: 17,
      color: _rgba(255, 132, 150, 110),
      antialias: true,
    );
    // Large anime eyes.
    for (final isRight in const [false, true]) {
      final center = isRight ? 310 : 202;
      img.fillCircle(
        canvas,
        x: center,
        y: 264,
        radius: 31,
        color: _rgba(255, 255, 255),
      );
      img.fillCircle(canvas, x: center, y: 267, radius: 23, color: p.eye);
      img.fillCircle(canvas, x: center, y: 270, radius: 13, color: ink);
      img.fillCircle(
        canvas,
        x: center - 9,
        y: 253,
        radius: 8,
        color: _rgba(255, 255, 255),
      );
      img.fillCircle(
        canvas,
        x: center + 8,
        y: 280,
        radius: 4,
        color: _rgba(255, 255, 255, 180),
      );
      // Upper lash.
      img.drawLine(
        canvas,
        x1: center - 30,
        y1: 240,
        x2: center + 30,
        y2: 236,
        color: ink,
        thickness: 8,
        antialias: true,
      );
    }
    // Brows.
    img.drawLine(
      canvas,
      x1: 174,
      y1: 214,
      x2: 224,
      y2: 204,
      color: hair,
      thickness: 5,
      antialias: true,
    );
    img.drawLine(
      canvas,
      x1: 288,
      y1: 204,
      x2: 338,
      y2: 214,
      color: hair,
      thickness: 5,
      antialias: true,
    );
    // Small nose + smile.
    img.drawLine(
      canvas,
      x1: 256,
      y1: 282,
      x2: 250,
      y2: 294,
      color: p.skinShade,
      thickness: 4,
      antialias: true,
    );
    img.fillCircle(canvas, x: 256, y: 326, radius: 10, color: p.lip);
    img.fillCircle(
      canvas,
      x: 256,
      y: 322,
      radius: 6,
      color: _rgba(255, 255, 255, 190),
    );
  }
}

class _AvatarPalette {
  final img.Color backgroundTop;
  final img.Color backgroundBottom;
  final img.Color skin;
  final img.Color skinShade;
  final img.Color hair;
  final img.Color shirt;
  final img.Color lip;
  final img.Color eye;

  const _AvatarPalette({
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.skin,
    required this.skinShade,
    required this.hair,
    required this.shirt,
    required this.lip,
    required this.eye,
  });

  factory _AvatarPalette.forName(String name, Random rng) {
    final hash = PersonAvatarService._stableHash(name);
    final backgrounds = [
      const [0xFFF5A65B, 0xFFD96C47],
      const [0xFF7FB7BE, 0xFF3E7C8A],
      const [0xFF9DBF9E, 0xFF4F7D5C],
      const [0xFFE8B4BC, 0xFFB76E79],
      const [0xFFB8A1D9, 0xFF6B5B95],
      const [0xFFF2CC8F, 0xFFC58C3B],
      const [0xFF8AC6D1, 0xFF4A7C9B],
    ];
    final skins = [
      const [0xFFFFE0BD, 0xFFEEC3A0],
      const [0xFFF4CFAD, 0xFFD9A57D],
      const [0xFFE3B58C, 0xFFC68E65],
      const [0xFFC68A63, 0xFFA66A47],
      const [0xFF9A6949, 0xFF7C5036],
      const [0xFF6F4A3A, 0xFF573629],
    ];
    final hairs = [
      const [0xFF241F1C, 0xFF3D2E26],
      const [0xFF4B3228, 0xFF6B4433],
      const [0xFF8B5A36, 0xFFA87345],
      const [0xFFD6A35C, 0xFFB8823E],
      const [0xFFE8D5A8, 0xFFC7AF78],
      const [0xFFB84A62, 0xFFE07A8C],
      const [0xFF5B4B8A, 0xFF7D6BB5],
      const [0xFF2F6F8F, 0xFF4B96B5],
    ];
    final shirts = [
      const [0xFFC05A2E, 0xFFE07A4A],
      const [0xFF4F7D5C, 0xFF76A87F],
      const [0xFFB8860B, 0xFFD9A62E],
      const [0xFF6B5B95, 0xFF9280C2],
      const [0xFF2F6F8F, 0xFF5CA2C2],
      const [0xFF8E3B46, 0xFFB95D6A],
      const [0xFF3E5C76, 0xFF6488A8],
    ];
    final eyes = [
      const [0xFF3F6B4F, 0xFF5E9B73],
      const [0xFF4B6FA8, 0xFF6E96D1],
      const [0xFF8A5A36, 0xFFB07A4D],
      const [0xFF6B4E8E, 0xFF9A79C4],
      const [0xFF3D7C85, 0xFF63A9B3],
    ];
    final bg = backgrounds[hash % backgrounds.length];
    final skin = skins[(hash ~/ 7) % skins.length];
    final hair = hairs[(hash ~/ 13) % hairs.length];
    final shirt = shirts[rng.nextInt(shirts.length)];
    final eye = eyes[rng.nextInt(eyes.length)];
    return _AvatarPalette(
      backgroundTop: _color(bg[0]),
      backgroundBottom: _color(bg[1]),
      skin: _color(skin[0]),
      skinShade: _color(skin[1]),
      hair: _color(hair[0]),
      shirt: _color(shirt[rng.nextInt(shirt.length)]),
      lip: img.ColorRgba8(190, 79, 92, 255),
      eye: _color(eye[rng.nextInt(eye.length)]),
    );
  }

  static img.Color _color(int argb) =>
      img.ColorRgba8((argb >> 16) & 0xff, (argb >> 8) & 0xff, argb & 0xff, 255);
}
