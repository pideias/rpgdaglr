import 'dart:convert';

import 'package:xml/xml.dart';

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
    this.tokenImage,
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
  final String? tokenImage;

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
    if (tokenImage != null) 'tokenImage': tokenImage!,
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
    if (text.startsWith('<')) return _fromXml(text);
    return _fromCsv(text);
  }

  static ImportedCharacter _fromXml(String text) {
    if (RegExp(r'<!DOCTYPE|<!ENTITY', caseSensitive: false).hasMatch(text)) {
      throw const FormatException(
        'XML com declarações externas não é aceito por segurança.',
      );
    }
    try {
      final root = XmlDocument.parse(text).rootElement;
      return _fromJson({root.name.local: _xmlElementValue(root)});
    } on XmlException {
      throw const FormatException('Não consegui interpretar esse XML.');
    }
  }

  static Object? _xmlElementValue(XmlElement element) {
    final values = <String, Object?>{};
    for (final attribute in element.attributes) {
      values['@${attribute.name.local}'] = attribute.value;
    }

    final groupedChildren = <String, List<XmlElement>>{};
    for (final child in element.childElements) {
      groupedChildren.putIfAbsent(child.name.local, () => []).add(child);
    }
    for (final entry in groupedChildren.entries) {
      final children = entry.value;
      values[entry.key] = children.length == 1
          ? _xmlElementValue(children.single)
          : children.map(_xmlElementValue).toList();
    }

    final text = element.children
        .whereType<XmlText>()
        .map((node) => node.value.trim())
        .where((value) => value.isNotEmpty)
        .join(' ');
    if (text.isNotEmpty) {
      if (values.isEmpty) return text;
      values['value'] = text;
    }
    return values;
  }

  static ImportedCharacter _fromJson(Object? value) {
    if (value is List) {
      if (value.isEmpty)
        throw const FormatException('O arquivo não contém fichas.');
      return _fromJson(value.first);
    }
    if (value is! Map) {
      throw const FormatException(
        'A ficha precisa ser um objeto JSON ou uma linha CSV.',
      );
    }

    final root = Map<String, dynamic>.from(value);
    for (final wrapper in [
      'character',
      'characters',
      'personagem',
      'personagens',
      'ficha',
      'sheet',
      'sheets',
      'data',
    ]) {
      final nested = root[wrapper];
      if (nested is Map || nested is List) return _fromJson(nested);
    }

    // Exports from the HomeDice account API wrap the actual custom fields in
    // `sheetFields`, while keeping name/class/system at the top level. Flatten
    // those fields at the root so the Ordem converter can see keys such as
    // `homedice.ordem.character.v1` and `powers[0].name`.
    final rawSheetFields = root['sheetFields'];
    Object? decodedSheetFields = rawSheetFields;
    if (rawSheetFields is String) {
      try {
        decodedSheetFields = jsonDecode(rawSheetFields);
      } on FormatException {
        decodedSheetFields = rawSheetFields;
      }
    }
    final fieldsRoot = <String, dynamic>{};
    if (decodedSheetFields is Map) {
      fieldsRoot.addAll(Map<String, dynamic>.from(decodedSheetFields));
      for (final entry in root.entries) {
        if (entry.key != 'sheetFields') {
          fieldsRoot[entry.key] = entry.value;
        }
      }
    } else {
      fieldsRoot.addAll(root);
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
          flat[path] = jsonEncode(item);
        } else {
          flat[path] = _stringValue(item);
        }
      }
    }

    flatten(fieldsRoot);
    return _build(flat);
  }

  static ImportedCharacter _fromCsv(String text) {
    final firstLine = text.split(RegExp(r'\r?\n')).first;
    final delimiter = [',', ';', '\t'].reduce(
      (best, candidate) =>
          _countOutsideQuotes(firstLine, candidate) >
              _countOutsideQuotes(firstLine, best)
          ? candidate
          : best,
    );
    final rows = _parseDelimited(
      text,
      delimiter,
    ).where((row) => row.any((cell) => cell.trim().isNotEmpty)).toList();
    if (rows.length < 2) {
      throw const FormatException(
        'CSV precisa ter cabeçalho e pelo menos uma linha de ficha.',
      );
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
        if (aliases.contains(key) && entry.value.trim().isNotEmpty)
          return entry.value.trim();
      }
      return null;
    }

    const nameKeys = {
      'name',
      'nome',
      'character',
      'charactername',
      'personagem',
    };
    const playerKeys = {
      'player',
      'playername',
      'jogador',
      'owner',
      'proprietario',
    };
    const classKeys = {
      'class',
      'classname',
      'characterclass',
      'classe',
      'classpersonagem',
    };
    const typeKeys = {'type', 'kind', 'actortype'};
    const levelKeys = {'level', 'lvl', 'nivel'};
    const hpKeys = {
      'hp',
      'health',
      'currenthp',
      'currenthitpoints',
      'pv',
      'pvatual',
      'vida',
      'hitpoints',
    };
    const maxHpKeys = {
      'maxhp',
      'maxhealth',
      'maximumhitpoints',
      'maxpv',
      'pvmax',
      'pvmaximo',
      'vidamax',
      'vidamaxima',
      'hitpointsmax',
      'hpmax',
    };
    const systemKeys = {'system', 'sistema', 'gamesystem', 'sistemaderpg'};
    const tokenImageKeys = {'tokenimage'};

    String? valueForPath(Set<String> suffixes) {
      for (final entry in rawFields.entries) {
        final key = _normalize(entry.key);
        if (suffixes.any(key.endsWith) && entry.value.trim().isNotEmpty) {
          return entry.value.trim();
        }
      }
      return null;
    }

    const currentHpPaths = {
      'attributeshpvalue',
      'attributeshpcurrent',
      'systemhpvalue',
      'hpvalue',
      'hpcurrent',
      'hitpointscurrent',
    };
    const maximumHpPaths = {
      'attributeshpmax',
      'attributeshpmaxvalue',
      'systemhpmax',
      'hpmax',
      'hpmaximum',
      'hitpointsmax',
      'hitpointsmaximum',
    };
    final hpText = valueFor(hpKeys) ?? valueForPath(currentHpPaths) ?? '10';
    final hpParts = hpText.split('/');
    final hp = _number(hpParts.first, fallback: 10);
    final maxHpText =
        valueFor(maxHpKeys) ??
        valueForPath(maximumHpPaths) ??
        (hpParts.length > 1 ? hpParts[1] : hpText);
    final recognized = {
      ...nameKeys,
      ...playerKeys,
      ...classKeys,
      ...typeKeys,
      ...levelKeys,
      ...hpKeys,
      ...maxHpKeys,
      ...systemKeys,
      ...tokenImageKeys,
    };
    final importedSystem = valueFor(systemKeys) ?? _inferSystem(rawFields);
    final extras = <String, String>{};
    for (final entry in rawFields.entries) {
      final normalized = _normalize(entry.key.split('.').last);
      final path = _normalize(entry.key);
      // A leaf called `name` inside an indexed collection (for example
      // `powers[0].name` or `inventory[2].name`) is the item's name, not the
      // character's name. Do not discard indexed data merely because its leaf
      // happens to match a top-level metadata alias.
      final isIndexedCollectionField = RegExp(r'\[\d+\]').hasMatch(entry.key);
      final isHitPointField =
          currentHpPaths.any(path.endsWith) ||
          maximumHpPaths.any(path.endsWith);
      if ((isIndexedCollectionField || !recognized.contains(normalized)) &&
          !isHitPointField &&
          entry.value.trim().isNotEmpty) {
        extras[entry.key] = entry.value.trim();
      }
    }

    return ImportedCharacter(
      name: valueFor(nameKeys) ?? 'Personagem importado',
      player: valueFor(playerKeys) ?? '',
      className: valueFor(classKeys) ?? '',
      level: _number(
        valueFor(levelKeys) ?? '1',
        fallback: 1,
      ).clamp(1, 100).toInt(),
      hp: hp.clamp(0, 100000).toInt(),
      maxHp: _number(maxHpText, fallback: hp).clamp(1, 100000).toInt(),
      fields: extras,
      system: importedSystem,
      tokenImage: valueFor(tokenImageKeys),
    );
  }

  static String _inferSystem(Map<String, String> fields) {
    final keys = fields.keys.map(_normalize).toSet();
    if (keys.any((key) => key.startsWith('build')) &&
        keys.contains('buildname') &&
        keys.any(
          (key) =>
              key.startsWith('buildproficiencies') ||
              key.startsWith('buildfeats') ||
              key.startsWith('buildspellcasters'),
        )) {
      return 'Pathfinder 2e';
    }

    final allKeys = keys.join(' ');
    if (allKeys.contains('dnd5e') ||
        allKeys.contains('dungeonsanddragons') ||
        allKeys.contains('5esrd')) {
      return 'D&D 5e';
    }
    if (allKeys.contains('ordemparanormal') ||
        allKeys.contains('crisagentid')) {
      return 'Ordem Paranormal';
    }
    if (allKeys.contains('mothership')) return 'Mothership';
    if (allKeys.contains('pathfinder') || allKeys.contains('pf2e')) {
      return 'Pathfinder 2e';
    }
    return '';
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
        if (character == '\r' && i + 1 < text.length && text[i + 1] == '\n')
          i++;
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
      int.tryParse(RegExp(r'-?\d+').firstMatch(value)?.group(0) ?? '') ??
      fallback;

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

  static String _stringValue(Object? value) =>
      value == null ? '' : value.toString();
}
