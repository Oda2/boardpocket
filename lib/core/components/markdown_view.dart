import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Lightweight, dependency-free Markdown renderer for game rules.
///
/// Supports the subset used by the offline catalog (`regras_markdown`):
/// headings (`#`–`####`, deeper levels clamp to `####`), paragraphs,
/// unordered (`-`, `*`, `•`) and ordered (`1.`) lists including nesting
/// and task items (`- [ ]`), tables with a `|---|---|` separator row,
/// horizontal rules (`---`), blockquotes (`>`), fenced code blocks and
/// inline `**bold**`, `*italic*` / `_italic_`, `` `code` ``,
/// `~~strikethrough~~` and `[text](url)` links (styled as text only —
/// tapping does nothing, by design).
///
/// A leading YAML front-matter block (`---` … `key: value` … `---`, as
/// present in the catalog rules) is skipped instead of rendered.
///
/// The widget shrink-wraps: it is a [Column] meant to live inside an
/// external scroll view. Only tables (and code blocks) scroll, and only
/// horizontally. Malformed Markdown never throws; unrecognized markup is
/// shown as plain text.
class MarkdownView extends StatelessWidget {
  final String markdown;

  const MarkdownView({super.key, required this.markdown});

  @override
  Widget build(BuildContext context) {
    final blocks = _parseBlocks(context, markdown);
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}

// ---------------------------------------------------------------------------
// Block parsing
// ---------------------------------------------------------------------------

final _headingRe = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
final _hrRe = RegExp(r'^\s{0,3}([-*_])(\s*\1){2,}\s*$');
final _quoteRe = RegExp(r'^\s{0,3}>\s?(.*)$');
final _unorderedRe = RegExp(r'^(\s*)[-*•]\s+(.*)$');
final _orderedRe = RegExp(r'^(\s*)(\d{1,9})[.)]\s+(.*)$');
final _fenceRe = RegExp(r'^\s{0,3}```');
final _frontMatterKeyRe = RegExp(r'^[A-Za-z_][\w-]*\s*:');

List<Widget> _parseBlocks(BuildContext context, String markdown) {
  final theme = Theme.of(context);
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final widgets = <Widget>[];
  var i = _skipFrontMatter(lines);

  void add(Widget child, {double top = 0, double bottom = 12}) {
    widgets.add(
      Padding(
        padding: EdgeInsets.only(
          top: widgets.isEmpty ? 0 : top,
          bottom: bottom,
        ),
        child: child,
      ),
    );
  }

  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();

    if (trimmed.isEmpty) {
      i++;
      continue;
    }

    // Fenced code block.
    if (_fenceRe.hasMatch(line)) {
      final buffer = StringBuffer();
      i++;
      while (i < lines.length && !_fenceRe.hasMatch(lines[i])) {
        buffer.writeln(lines[i]);
        i++;
      }
      i++; // closing fence (or past the end — tolerated)
      add(_codeBlock(context, buffer.toString().trimRight()));
      continue;
    }

    // Heading.
    final heading = _headingRe.firstMatch(trimmed);
    if (heading != null) {
      final level = heading.group(1)!.length.clamp(1, 4);
      add(
        Semantics(
          header: true,
          child: _richText(
            context,
            heading.group(2)!,
            _headingStyle(theme, level),
          ),
        ),
        top: level <= 2 ? 20 : 16,
        bottom: 8,
      );
      i++;
      continue;
    }

    // Horizontal rule.
    if (_hrRe.hasMatch(line)) {
      add(
        Divider(color: theme.colorScheme.outline, thickness: 1, height: 1),
        top: 4,
        bottom: 16,
      );
      i++;
      continue;
    }

    // Blockquote: consecutive `>` lines, rendered recursively so lists
    // and emphasis inside the quote keep working.
    if (_quoteRe.hasMatch(line)) {
      final quoted = <String>[];
      while (i < lines.length) {
        final match = _quoteRe.firstMatch(lines[i]);
        if (match == null) break;
        quoted.add(match.group(1)!);
        i++;
      }
      add(_blockquote(context, quoted.join('\n')));
      continue;
    }

    // Table: a row containing `|` followed by a separator row.
    if (line.contains('|') &&
        i + 1 < lines.length &&
        _isTableSeparator(lines[i + 1])) {
      final header = _splitTableRow(line);
      final alignments = _splitTableRow(lines[i + 1])
          .map(_alignmentOf)
          .toList();
      i += 2;
      final rows = <List<String>>[];
      while (i < lines.length &&
          lines[i].trim().isNotEmpty &&
          lines[i].contains('|')) {
        rows.add(_splitTableRow(lines[i]));
        i++;
      }
      add(_table(context, header, alignments, rows));
      continue;
    }

    // List: consecutive items (either kind) plus indented continuations.
    if (_unorderedRe.hasMatch(line) || _orderedRe.hasMatch(line)) {
      final items = <_ListItem>[];
      while (i < lines.length) {
        final current = lines[i];
        final unordered = _unorderedRe.firstMatch(current);
        final ordered = unordered == null
            ? _orderedRe.firstMatch(current)
            : null;
        if (unordered != null) {
          items.add(
            _ListItem(
              indent: unordered.group(1)!.length,
              marker: null,
              text: unordered.group(2)!.trim(),
            ),
          );
          i++;
        } else if (ordered != null) {
          items.add(
            _ListItem(
              indent: ordered.group(1)!.length,
              marker: '${ordered.group(2)}.',
              text: ordered.group(3)!.trim(),
            ),
          );
          i++;
        } else if (current.trim().isNotEmpty &&
            current.startsWith(RegExp(r'\s{2,}')) &&
            items.isNotEmpty) {
          // Wrapped continuation of the previous item.
          items.last.text = '${items.last.text} ${current.trim()}';
          i++;
        } else {
          break;
        }
      }
      add(_list(context, items), bottom: 12);
      continue;
    }

    // Paragraph: gather until a blank line or another block starts.
    final paragraph = <String>[];
    while (i < lines.length) {
      final current = lines[i];
      if (current.trim().isEmpty) break;
      if (paragraph.isNotEmpty && _startsBlock(lines, i)) break;
      paragraph.add(current.trim());
      i++;
    }
    add(_richText(context, paragraph.join(' '), _bodyStyle(theme)));
  }

  return widgets;
}

/// Returns the index of the first content line, skipping a YAML
/// front-matter block when the document starts with one.
int _skipFrontMatter(List<String> lines) {
  var start = 0;
  while (start < lines.length && lines[start].trim().isEmpty) {
    start++;
  }
  if (start >= lines.length || lines[start].trim() != '---') return 0;
  var sawKey = false;
  for (var i = start + 1; i < lines.length && i <= start + 60; i++) {
    final line = lines[i].trim();
    if (line == '---' || line == '...') {
      return sawKey ? i + 1 : 0;
    }
    if (_frontMatterKeyRe.hasMatch(line)) sawKey = true;
  }
  return 0;
}

bool _startsBlock(List<String> lines, int i) {
  final line = lines[i];
  return _headingRe.hasMatch(line.trim()) ||
      _hrRe.hasMatch(line) ||
      _quoteRe.hasMatch(line) ||
      _fenceRe.hasMatch(line) ||
      _unorderedRe.hasMatch(line) ||
      _orderedRe.hasMatch(line) ||
      (line.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1]));
}

// ---------------------------------------------------------------------------
// Block widgets
// ---------------------------------------------------------------------------

TextStyle _bodyStyle(ThemeData theme) =>
    (theme.textTheme.bodyLarge ?? const TextStyle(fontSize: 16)).copyWith(
      height: 1.55,
    );

TextStyle _headingStyle(ThemeData theme, int level) {
  final textTheme = theme.textTheme;
  return switch (level) {
    1 => textTheme.headlineMedium ?? const TextStyle(fontSize: 24),
    2 => textTheme.headlineSmall ?? const TextStyle(fontSize: 20),
    3 => (textTheme.titleMedium ?? const TextStyle(fontSize: 16)).copyWith(
      color: theme.brightness == Brightness.dark
          ? AppColors.primaryLight
          : AppColors.primaryDark,
    ),
    _ => (textTheme.titleSmall ?? const TextStyle(fontSize: 14)).copyWith(
      letterSpacing: 0.4,
      color: theme.colorScheme.onSurfaceVariant,
    ),
  };
}

Widget _blockquote(BuildContext context, String content) {
  final theme = Theme.of(context);
  return Container(
    decoration: BoxDecoration(
      color: theme.colorScheme.surface.withValues(alpha: 0.65),
      border: Border(
        left: BorderSide(
          color: theme.brightness == Brightness.dark
              ? AppColors.sage
              : AppColors.sageDark,
          width: 3,
        ),
      ),
      borderRadius: const BorderRadius.only(
        topRight: Radius.circular(AppRadius.sm),
        bottomRight: Radius.circular(AppRadius.sm),
      ),
    ),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
    child: MarkdownView(markdown: content),
  );
}

Widget _codeBlock(BuildContext context, String code) {
  final theme = Theme.of(context);
  return Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: theme.colorScheme.surface,
      border: Border.all(color: theme.colorScheme.outline),
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    padding: const EdgeInsets.all(12),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Text(
        code,
        style: (theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 14))
            .copyWith(fontFamily: 'monospace', height: 1.45),
      ),
    ),
  );
}

class _ListItem {
  final int indent;
  final String? marker; // null → bullet
  String text;

  _ListItem({required this.indent, required this.marker, required this.text});
}

Widget _list(BuildContext context, List<_ListItem> items) {
  final theme = Theme.of(context);
  final body = _bodyStyle(theme);
  final minIndent = items.map((e) => e.indent).reduce((a, b) => a < b ? a : b);

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final item in items)
        Padding(
          padding: EdgeInsets.only(
            left: ((item.indent - minIndent) ~/ 2).clamp(0, 3) * 20.0,
            bottom: 5,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: item.marker == null ? 20 : 30,
                child: Text(
                  _markerFor(item),
                  style: body.copyWith(
                    color: theme.brightness == Brightness.dark
                        ? AppColors.primaryLight
                        : AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(child: _richText(context, _textFor(item), body)),
            ],
          ),
        ),
    ],
  );
}

String _markerFor(_ListItem item) {
  if (item.marker != null) return item.marker!;
  if (item.text.startsWith('[ ] ')) return '☐';
  if (item.text.startsWith('[x] ') || item.text.startsWith('[X] ')) {
    return '☑';
  }
  return '•';
}

String _textFor(_ListItem item) {
  final text = item.text;
  if (text.startsWith('[ ] ') ||
      text.startsWith('[x] ') ||
      text.startsWith('[X] ')) {
    return text.substring(4);
  }
  return text;
}

// ---------------------------------------------------------------------------
// Tables
// ---------------------------------------------------------------------------

bool _isTableSeparator(String line) {
  if (!line.contains('-')) return false;
  final cells = _splitTableRow(line);
  if (cells.isEmpty) return false;
  return cells.every((cell) => RegExp(r'^:?-+:?$').hasMatch(cell));
}

List<String> _splitTableRow(String line) {
  var row = line.trim();
  if (row.startsWith('|')) row = row.substring(1);
  if (row.endsWith('|') && !row.endsWith(r'\|')) {
    row = row.substring(0, row.length - 1);
  }
  return row
      .split(RegExp(r'(?<!\\)\|'))
      .map((cell) => cell.trim().replaceAll(r'\|', '|'))
      .toList();
}

TextAlign _alignmentOf(String separatorCell) {
  final left = separatorCell.startsWith(':');
  final right = separatorCell.endsWith(':');
  if (left && right) return TextAlign.center;
  if (right) return TextAlign.right;
  return TextAlign.left;
}

Widget _table(
  BuildContext context,
  List<String> header,
  List<TextAlign> alignments,
  List<List<String>> rows,
) {
  final theme = Theme.of(context);
  final columns = header.length;
  final cellStyle =
      (theme.textTheme.bodyMedium ?? const TextStyle(fontSize: 14)).copyWith(
        height: 1.45,
      );
  final headerStyle = cellStyle.copyWith(fontWeight: FontWeight.w700);
  final border = theme.colorScheme.outline;

  TableCell cell(String text, int column, {required bool isHeader}) {
    return TableCell(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64, maxWidth: 300),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: _richText(
            context,
            text,
            isHeader ? headerStyle : cellStyle,
            textAlign: column < alignments.length
                ? alignments[column]
                : TextAlign.left,
          ),
        ),
      ),
    );
  }

  List<String> normalize(List<String> row) => [
    for (var c = 0; c < columns; c++) c < row.length ? row[c] : '',
  ];

  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Table(
        border: TableBorder.all(color: border),
        defaultColumnWidth: const IntrinsicColumnWidth(),
        children: [
          TableRow(
            decoration: BoxDecoration(
              color:
                  (theme.brightness == Brightness.dark
                          ? AppColors.sageDark
                          : AppColors.sage)
                      .withValues(alpha: 0.28),
            ),
            children: [
              for (var c = 0; c < columns; c++)
                cell(header[c], c, isHeader: true),
            ],
          ),
          for (var r = 0; r < rows.length; r++)
            TableRow(
              decoration: BoxDecoration(
                color: r.isOdd
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.045)
                    : theme.colorScheme.surface.withValues(alpha: 0.55),
              ),
              children: [
                for (var c = 0; c < columns; c++)
                  cell(normalize(rows[r])[c], c, isHeader: false),
              ],
            ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Inline parsing
// ---------------------------------------------------------------------------

Widget _richText(
  BuildContext context,
  String text,
  TextStyle style, {
  TextAlign textAlign = TextAlign.left,
}) {
  return Text.rich(
    TextSpan(children: _parseInline(context, text, style)),
    textAlign: textAlign,
  );
}

/// Recursive-descent inline parser. Anything it cannot match is emitted
/// as literal text, so malformed markup degrades gracefully.
List<InlineSpan> _parseInline(
  BuildContext context,
  String text,
  TextStyle style,
) {
  final theme = Theme.of(context);
  final spans = <InlineSpan>[];
  final plain = StringBuffer();
  var i = 0;

  void flush() {
    if (plain.isNotEmpty) {
      spans.add(TextSpan(text: plain.toString(), style: style));
      plain.clear();
    }
  }

  void addStyled(String content, TextStyle contentStyle) {
    flush();
    spans.addAll(_parseInline(context, content, contentStyle));
  }

  while (i < text.length) {
    final char = text[i];
    final rest = text.substring(i);

    // Backslash escape of punctuation.
    if (char == r'\' && i + 1 < text.length && _isPunctuation(text[i + 1])) {
      plain.write(text[i + 1]);
      i += 2;
      continue;
    }

    // Inline code: literal content, no nested parsing.
    if (char == '`') {
      final end = text.indexOf('`', i + 1);
      if (end > i + 1) {
        flush();
        spans.add(
          TextSpan(
            text: text.substring(i + 1, end),
            style: style.copyWith(
              fontFamily: 'monospace',
              fontSize: (style.fontSize ?? 16) * 0.92,
              backgroundColor: theme.colorScheme.outline.withValues(
                alpha: 0.35,
              ),
            ),
          ),
        );
        i = end + 1;
        continue;
      }
    }

    // Image ![alt](url) → alt text only; link [text](url) → styled text.
    final isImage = rest.startsWith('![');
    if (isImage || char == '[') {
      final labelStart = i + (isImage ? 2 : 1);
      final labelEnd = text.indexOf('](', labelStart);
      if (labelEnd > labelStart) {
        final urlEnd = text.indexOf(')', labelEnd + 2);
        if (urlEnd > labelEnd + 1) {
          final label = text.substring(labelStart, labelEnd);
          if (isImage) {
            addStyled(label, style.copyWith(fontStyle: FontStyle.italic));
          } else {
            addStyled(
              label,
              style.copyWith(
                color: theme.brightness == Brightness.dark
                    ? AppColors.primaryLight
                    : AppColors.primary,
                decoration: TextDecoration.underline,
                decorationColor: theme.brightness == Brightness.dark
                    ? AppColors.primaryLight
                    : AppColors.primary,
              ),
            );
          }
          i = urlEnd + 1;
          continue;
        }
      }
    }

    // Bold + italic, then bold, then strikethrough.
    final triple = rest.startsWith('***') || rest.startsWith('___');
    final double =
        rest.startsWith('**') || rest.startsWith('__') || rest.startsWith('~~');
    if (triple || double) {
      final marker = rest.substring(0, triple ? 3 : 2);
      final end = text.indexOf(marker, i + marker.length);
      if (end > i + marker.length) {
        final content = text.substring(i + marker.length, end);
        final contentStyle = marker == '~~'
            ? style.copyWith(decoration: TextDecoration.lineThrough)
            : style.copyWith(
                fontWeight: FontWeight.w700,
                fontStyle: triple ? FontStyle.italic : style.fontStyle,
              );
        addStyled(content, contentStyle);
        i = end + marker.length;
        continue;
      }
    }

    // Italic with *…* or _…_ (underscores only at word boundaries, so
    // identifiers like player_count stay literal).
    if (char == '*' || char == '_') {
      final boundaryOk =
          char == '*' ||
          i == 0 ||
          _isPunctuation(text[i - 1]) ||
          text[i - 1] == ' ';
      if (boundaryOk) {
        final end = text.indexOf(char, i + 1);
        final closingOk =
            end > i + 1 &&
            (char == '*' ||
                end + 1 >= text.length ||
                _isPunctuation(text[end + 1]) ||
                text[end + 1] == ' ');
        if (closingOk) {
          addStyled(
            text.substring(i + 1, end),
            style.copyWith(fontStyle: FontStyle.italic),
          );
          i = end + 1;
          continue;
        }
      }
    }

    plain.write(char);
    i++;
  }

  flush();
  return spans;
}

bool _isPunctuation(String char) =>
    RegExp(r'''[!"#$%&'()*+,\-./:;<=>?@\[\\\]^_`{|}~]''').hasMatch(char);
