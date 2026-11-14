import 'dart:convert';

class ImportedCharacter {
  const ImportedCharacter({
    required this.name,
    required this.player,
    required this.className,
    required this.level,
    required this.hp,
    required this.maxHp,
    required this.fields,
    this.system = '',
    this.kind = 'character',
  });

  final String name;
  final String player;
  final String className;
  final int level;
  final int hp;
  final int maxHp;
  final Map<String, String> fields;
  final String system;
  final String kind;

  Map<String, Object> toJson() => {
        'name': name,
        'player': player,
        'className': className,
        'level': level,
        'hp': hp,
        'maxHp': maxHp,
        'sheetFields': fields,
        'system': system,
        'kind': kind,
      };
}

class SheetImporter {
  static ImportedCharacter parse(String contents) {
    final text = contents.replaceFirst('\uFEFF', '').trim();
    if (text.isEmpty) throw const FormatException('O arquivo está vazio.');

    if (text.startsWith('{') || text.startsWith('[')) {
      try {
        return _fromJson(jsonDecode(text));
      } on FormatException {
        rethrow;
      } catch (_) {
        throw const FormatException('Não consegui interpretar esse JSON.');
      }
    }
    return _fromCsv(text);
  }

  static ImportedCharacter _fromJson(Object? value) {
    if (value is List) {
      if (value.isEmpty) throw const FormatException('O arquivo não contém fichas.');
      return _fromJson(value.first);
    }
    if (value is! Map) {
      throw const FormatException('A ficha precisa ser um objeto JSON ou uma linha CSV.');
    }

    final root = Map<String, dynamic>.from(value);
    for (final wrapper in ['character', 'characters', 'personagem', 'personagens', 'ficha', 'sheet', 'sheets', 'data']) {
      final nested = root[wrapper];
      if (nested is Map || nested is List) return _fromJson(nested);
    }

    final flat = <String, String>{};
    void flatten(Map map, [String prefix = '']) {
      for (final entry in map.entries) {
        final key = entry.key.toString();
        final path = prefix.isEmpty ? key : '$prefix.$key';
        final item = entry.value;
        if (item is Map) {
          flatten(item, path);
        } else if (item is List) {
          flat[path] = item.map(_stringValue).where((part) => part.isNotEmpty).join(', ');
        } else {
          flat[path] = _stringValue(item);
        }
      }
    }

    flatten(root);
    return _build(flat);
  }

  static ImportedCharacter _fromCsv(String text) {
    final firstLine = text.split(RegExp(r'\r?\n')).first;
    final delimiter = [',', ';', '\t'].reduce((best, candidate) =>
        _countOutsideQuotes(firstLine, candidate) > _countOutsideQuotes(firstLine, best) ? candidate : best);
    final rows = _parseDelimited(text, delimiter).where((row) => row.any((cell) => cell.trim().isNotEmpty)).toList();
    if (rows.length < 2) {
      throw const FormatException('CSV precisa ter cabeçalho e pelo menos uma linha de ficha.');
    }

    final headers = rows.first;
    final values = rows[1];
    final fields = <String, String>{};
    for (var index = 0; index < headers.length; index++) {
      final header = headers[index].trim();
      if (header.isEmpty) continue;
      fields[header] = index < values.length ? values[index].trim() : '';
    }
    return _build(fields);
  }

  static ImportedCharacter _build(Map<String, String> rawFields) {
    String? valueFor(Set<String> aliases) {
      for (final entry in rawFields.entries) {
        final key = _normalize(entry.key.split('.').last);
        if (aliases.contains(key) && entry.value.trim().isNotEmpty) return entry.value.trim();
      }
      return null;
    }

    const nameKeys = {'name', 'nome', 'character', 'charactername', 'personagem'};
    const playerKeys = {'player', 'playername', 'jogador', 'owner', 'proprietario'};
    const classKeys = {'class', 'classname', 'classe', 'classpersonagem'};
    const levelKeys = {'level', 'lvl', 'nivel'};
    const hpKeys = {'hp', 'health', 'currenthp', 'pv', 'pvatual', 'vida', 'hitpoints'};
    const maxHpKeys = {'maxhp', 'maxhealth', 'maxpv', 'pvmax', 'pvmaximo', 'vidamax', 'vidamaxima', 'hitpointsmax', 'hpmax'};
    const systemKeys = {'system', 'sistema', 'gamesystem', 'sistemaderpg'};

    final hpText = valueFor(hpKeys) ?? '10';
    final hpParts = hpText.split('/');
    final hp = _number(hpParts.first, fallback: 10);
    final maxHpText = valueFor(maxHpKeys) ?? (hpParts.length > 1 ? hpParts[1] : hpText);
    final recognized = {...nameKeys, ...playerKeys, ...classKeys, ...levelKeys, ...hpKeys, ...maxHpKeys};
    final extras = <String, String>{};
    for (final entry in rawFields.entries) {
      final normalized = _normalize(entry.key.split('.').last);
      if (!recognized.contains(normalized) && entry.value.trim().isNotEmpty) {
        extras[entry.key] = entry.value.trim();
      }
    }

    return ImportedCharacter(
      name: valueFor(nameKeys) ?? 'Personagem importado',
      player: valueFor(playerKeys) ?? '',
      className: valueFor(classKeys) ?? '',
      level: _number(valueFor(levelKeys) ?? '1', fallback: 1).clamp(1, 100).toInt(),
      hp: hp.clamp(0, 100000).toInt(),
      maxHp: _number(maxHpText, fallback: hp).clamp(1, 100000).toInt(),
      fields: extras,
      system: valueFor(systemKeys) ?? '',
    );
  }

  static List<List<String>> _parseDelimited(String text, String delimiter) {
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    for (var i = 0; i < text.length; i++) {
      final character = text[i];
      if (character == '"') {
        if (quoted && i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted && character == delimiter) {
        row.add(cell.toString());
        cell.clear();
      } else if (!quoted && (character == '\n' || character == '\r')) {
        if (character == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = <String>[];
      } else {
        cell.write(character);
      }
    }
    row.add(cell.toString());
    rows.add(row);
    return rows;
  }

  static int _countOutsideQuotes(String text, String character) {
    var count = 0;
    var quoted = false;
    for (final current in text.split('')) {
      if (current == '"') {
        quoted = !quoted;
      } else if (!quoted && current == character) {
        count++;
      }
    }
    return count;
  }

  static int _number(String value, {required int fallback}) =>
      int.tryParse(RegExp(r'-?\d+').firstMatch(value)?.group(0) ?? '') ?? fallback;

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]'), '')
      .replaceAll('á', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('â', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ç', 'c');

  static String _stringValue(Object? value) => value == null ? '' : value.toString();
}
