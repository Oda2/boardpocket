// Interactive catalog migration generator (make catalog-migration).
//
// Asks what to do — insert / update / rename / delete / several ops —
// validates, shows a summary, and only then writes atomically:
// assets/database/games.json (source of truth), catalog/migrations/
// NNNN.json.br (immutable once merged) and catalog/manifest.json.
// Publishing = merging the PR; the app updates manually from raw.
//
// Non-interactive (automation/tests):
//   dart run tool/catalog_migration.dart --op insert --from game.json
//   dart run tool/catalog_migration.dart --op update --from game.json
//   dart run tool/catalog_migration.dart --op rename --slug old --to new
//   dart run tool/catalog_migration.dart --op delete --slug x --reason y
//   [--name add-flip7] [--dry-run] [--yes]
import 'dart:convert';
import 'dart:io';

import 'package:brotli/brotli.dart';
import 'package:boardpocket/data/models/scoring_preset.dart';

import '_catalog_snapshot.dart';
import '_sha256.dart';

const _gamesPath = 'assets/database/games.json';
const _manifestPath = 'catalog/manifest.json';
const _rulesPath = 'assets/database/game_rules_custom.json';
final _slugPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');

String _ask(String label, {String? fallback}) {
  stdout.write(fallback == null ? '$label: ' : '$label [$fallback]: ');
  final line = stdin.readLineSync()?.trim() ?? '';
  return line.isEmpty ? (fallback ?? '') : line;
}

String _slugify(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

void _validateGame(
  Map<String, dynamic> game,
  Set<String> slugs, {
  required bool mustBeNew,
}) {
  final slug = game['slug']?.toString() ?? '';
  if (!_slugPattern.hasMatch(slug)) {
    throw FormatException('slug inválido: "$slug" (use a-z, 0-9, -)');
  }
  if (mustBeNew && slugs.contains(slug)) {
    throw FormatException('slug já existe: $slug');
  }
  if ((game['nome']?.toString() ?? '').trim().isEmpty) {
    throw const FormatException('nome é obrigatório');
  }
  final cover = game['link_capa']?.toString() ?? '';
  if (cover.isNotEmpty && !cover.startsWith('https://')) {
    throw const FormatException('link_capa precisa ser https');
  }
}

Map<String, dynamic> _promptGame(Set<String> slugs, {required bool isNew}) {
  final name = _ask('Nome do jogo');
  final slug = _ask('Slug', fallback: _slugify(name));
  final game = <String, dynamic>{
    'nome': name,
    'slug': slug,
    'descricao': {
      'en': _ask('Descrição (en, Enter pula)'),
      'ptbr': _ask('Descrição (pt-BR, Enter pula)'),
    },
    'regras_markdown': {'en': '', 'ptbr': ''},
    'ano_lancamento': _ask('Ano de lançamento (Enter pula)'),
    'pais': _ask('País (Enter pula)'),
    'link_capa': _ask('URL da capa https (Enter pula)'),
    'idioma_original': '',
    'verificacao': 'manual',
    'jogadores': _ask('Jogadores, ex. 2 a 4 (Enter pula)'),
    'tempo_min': _ask('Tempo em minutos (Enter pula)'),
    'idade_min': _ask('Idade mínima (Enter pula)'),
  };
  final rulesFile = _ask('Arquivo .md de regras pt-BR (Enter pula)');
  if (rulesFile.isNotEmpty) {
    (game['regras_markdown'] as Map)['ptbr'] = File(rulesFile)
        .readAsStringSync();
  }
  _validateGame(game, slugs, mustBeNew: isNew);
  return game;
}

Future<void> main(List<String> args) async {
  final flags = <String, String>{};
  var dryRun = false, yes = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--dry-run') {
      dryRun = true;
    } else if (args[i] == '--yes') {
      yes = true;
    } else if (args[i].startsWith('--') && i + 1 < args.length) {
      flags[args[i].substring(2)] = args[++i];
    }
  }

  final games = (jsonDecode(await File(_gamesPath).readAsString()) as List)
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
  final bySlug = {for (final g in games) g['slug'].toString(): g};
  final rulesFile = File(_rulesPath);
  final rules = rulesFile.existsSync()
      ? (jsonDecode(await rulesFile.readAsString()) as List)
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList()
      : <Map<String, dynamic>>[];
  final ruleBySlug = {for (final rule in rules) rule['slug'].toString(): rule};
  final manifestFile = File(_manifestPath);
  final manifest = manifestFile.existsSync()
      ? (jsonDecode(await manifestFile.readAsString()) as Map)
            .cast<String, dynamic>()
      : <String, dynamic>{
          'catalog_version': 0,
          'schema': 1,
          'migrations': <dynamic>[],
        };
  final version = ((manifest['catalog_version'] as num?)?.toInt() ?? 0) + 1;

  final ops = <Map<String, dynamic>>[];
  var added = 0, updated = 0, deleted = 0;

  void addOp(String kind, Map<String, String> f) {
    switch (kind) {
      case 'insert':
      case 'update':
        final game = f['from'] != null
            ? (jsonDecode(File(f['from']!).readAsStringSync()) as Map)
                  .cast<String, dynamic>()
            : _promptGame(bySlug.keys.toSet(), isNew: kind == 'insert');
        _validateGame(game, bySlug.keys.toSet(), mustBeNew: kind == 'insert');
        if (kind == 'update' && !bySlug.containsKey(game['slug'])) {
          throw FormatException('jogo não existe: ${game['slug']}');
        }
        ops.add({'op': 'upsert', 'game': game});
        kind == 'insert' ? added++ : updated++;
      case 'rename':
        final from = f['slug'] ?? _ask('Slug atual');
        final to = f['to'] ?? _ask('Slug novo');
        if (!bySlug.containsKey(from)) {
          throw FormatException('slug não existe: $from');
        }
        if (bySlug.containsKey(to) || !_slugPattern.hasMatch(to)) {
          throw FormatException('slug destino inválido/ocupado: $to');
        }
        ops.add({'op': 'rename', 'from': from, 'to': to});
        updated++;
      case 'delete':
        final slug = f['slug'] ?? _ask('Slug a deletar');
        if (!bySlug.containsKey(slug)) {
          throw FormatException('slug não existe: $slug');
        }
        final reason = f['reason'] ?? _ask('Motivo');
        if (!yes && f['slug'] == null) {
          final confirm = _ask(
            'Delete tira do catálogo (nunca da coleção). Digite o slug pra confirmar',
          );
          if (confirm != slug) throw const FormatException('cancelado');
        }
        ops.add({'op': 'delete', 'slug': slug, 'reason': reason});
        deleted++;
      case 'upsert-rule':
        final path = f['from'] ?? _ask('Arquivo JSON da regra');
        final raw = jsonDecode(File(path).readAsStringSync());
        if (raw is! Map) throw const FormatException('regra inválida');
        final preset = ScoringPreset.fromJson(
          raw.cast<String, dynamic>(),
          builtIn: true,
        );
        ops.add({'op': 'upsert_rule', 'rule': preset.toJson()});
      case 'delete-rule':
        final slug = f['slug'] ?? _ask('Slug da regra');
        if (!ruleBySlug.containsKey(slug)) {
          throw FormatException('regra não existe: $slug');
        }
        ops.add({'op': 'delete_rule', 'slug': slug});
      default:
        throw FormatException('op desconhecida: $kind');
    }
  }

  try {
    if (flags.containsKey('op')) {
      addOp(flags['op']!, flags);
    } else {
      while (true) {
        stdout.writeln('\nO que você quer fazer?');
        stdout.writeln('[1] Inserir jogo novo   [2] Atualizar existente');
        stdout.writeln('[3] Renomear slug       [4] Deletar jogo');
        stdout.writeln('[5] Inserir/atualizar regra de pontuação');
        stdout.writeln('[6] Deletar regra de pontuação');
        stdout.writeln('[7] Concluir (${ops.length} op(s) acumuladas)');
        final choice = _ask('Escolha');
        const kinds = {
          '1': 'insert',
          '2': 'update',
          '3': 'rename',
          '4': 'delete',
          '5': 'upsert-rule',
          '6': 'delete-rule',
        };
        if (choice == '7') break;
        final kind = kinds[choice];
        if (kind == null) {
          stdout.writeln('Opção inválida.');
          continue;
        }
        addOp(kind, const {});
      }
    }
  } on FormatException catch (e) {
    stderr.writeln('Erro: ${e.message}. Nada foi escrito.');
    exitCode = 1;
    return;
  }
  if (ops.isEmpty) {
    stdout.writeln('Nenhuma operação. Nada foi escrito.');
    return;
  }

  final name =
      flags['name'] ??
      (yes
          ? 'migration-$version'
          : _ask('Nome da migration', fallback: 'migration-$version'));
  final migration = {
    'version': version,
    'name': name,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'schema': 1,
    'ops': ops,
  };
  final ruleOps = ops.where(
    (op) => op['op'] == 'upsert_rule' || op['op'] == 'delete_rule',
  );
  stdout.writeln(
    '\nMigration $version "$name": +$added novos, $updated atualizados, $deleted removidos, '
    '${ruleOps.length} regra(s)',
  );
  for (final op in ops) {
    stdout.writeln(
      '  - ${op['op']} ${op['slug'] ?? op['from'] ?? (op['game'] as Map?)?['slug'] ?? (op['rule'] as Map?)?['slug']}',
    );
  }
  if (dryRun) {
    stdout.writeln('[dry-run] Nada foi escrito.');
    return;
  }
  if (!yes && _ask('Confirmar e escrever? [s/N]') != 's') {
    stdout.writeln('Cancelado. Nada foi escrito.');
    return;
  }

  // Apply to games.json / game_rules_custom.json (sources of truth).
  var gamesChanged = false;
  var rulesChanged = false;
  for (final op in ops) {
    switch (op['op']) {
      case 'upsert':
        final game = (op['game'] as Map).cast<String, dynamic>();
        final i = games.indexWhere((g) => g['slug'] == game['slug']);
        i >= 0 ? games[i] = game : games.add(game);
        gamesChanged = true;
      case 'rename':
        final g = games.firstWhere((g) => g['slug'] == op['from']);
        g['slug'] = op['to'];
        gamesChanged = true;
      case 'delete':
        games.removeWhere((g) => g['slug'] == op['slug']);
        gamesChanged = true;
      case 'upsert_rule':
        final rule = (op['rule'] as Map).cast<String, dynamic>();
        final i = rules.indexWhere((r) => r['slug'] == rule['slug']);
        i >= 0 ? rules[i] = rule : rules.add(rule);
        rulesChanged = true;
      case 'delete_rule':
        rules.removeWhere((r) => r['slug'] == op['slug']);
        rulesChanged = true;
    }
  }

  final fileName = 'migrations/${version.toString().padLeft(4, '0')}.json.br';
  final bytes = brotli.encode(utf8.encode(jsonEncode(migration)));
  final migrationFile = File('catalog/$fileName');
  if (migrationFile.existsSync()) {
    stderr.writeln(
      'Erro: catalog/$fileName já existe (colisão de número '
      'entre branches). Atualize a main e rode de novo.',
    );
    exitCode = 1;
    return;
  }
  await migrationFile.parent.create(recursive: true);
  await migrationFile.writeAsBytes(bytes, flush: true);
  if (gamesChanged) {
    await File(_gamesPath)
        .writeAsString(const JsonEncoder.withIndent('  ').convert(games));
  }
  if (rulesChanged) {
    await rulesFile.parent.create(recursive: true);
    await rulesFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(rules),
    );
  }
  final migrations = (manifest['migrations'] as List? ?? [])
    ..add({
      'version': version,
      'file': fileName,
      'bytes': bytes.length,
      'sha256': sha256Hex(bytes),
      'games_added': added,
      'games_updated': updated,
      'games_deleted': deleted,
      if (ruleOps.isNotEmpty) 'rules_updated': ruleOps.length,
      if (ruleOps.isNotEmpty) 'min_app_version': '0.9.0',
    });
  manifest
    ..['catalog_version'] = version
    ..['generated_at'] = DateTime.now().toUtc().toIso8601String()
    ..['migrations'] = migrations;
  await manifestFile.parent.create(recursive: true);
  await manifestFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );

  stdout.writeln(
    '\nEscrito: catalog/$fileName (${bytes.length} bytes), '
    'catalog/manifest.json, assets/database/games.json',
  );
  stdout.writeln(
    'Próximo passo: revise com git diff, abra o PR; ao '
    'mergear na main fica disponível no update manual do app.',
  );
  // Snapshot threshold: after 20 migrations since the snapshot,
  // regenerate it in the same PR so fresh installs do not replay a
  // long migration chain (and git only collects the ~5 MB binary
  // once per threshold, not per migration).
  final snapshotVersion =
      ((manifest['snapshot'] as Map?)?['version'] as num?)?.toInt() ?? 0;
  if (gamesChanged && version - snapshotVersion >= catalogSnapshotThreshold) {
    stdout.writeln(
      'Limiar de snapshot atingido '
      '($catalogSnapshotThreshold migrations desde v$snapshotVersion); '
      'regenerando catalog/snapshot/...',
    );
    // Index must reflect the new base before snapshotting it.
    final indexResult = await Process.run('dart', [
      'run',
      'tool/build_catalog.dart',
    ]);
    if (indexResult.exitCode != 0) {
      stderr.writeln(
        'Erro regenerando o índice; snapshot NÃO gerado. '
        'Rode `make catalog && make catalog-snapshot`.',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln(generateCatalogSnapshot());
    stdout.writeln(
      'Inclua no PR: catalog/snapshot/games.json.br, '
      'catalog/snapshot/index.json.br, catalog/manifest.json, '
      'assets/database/index.json',
    );
  } else {
    stdout.writeln(
      'Lembrete: a base completa não vai mais no APK; quem instalar '
      'baixa o snapshot + migrations. Snapshot regenera sozinho a '
      'cada $catalogSnapshotThreshold migrations.',
    );
  }
}
