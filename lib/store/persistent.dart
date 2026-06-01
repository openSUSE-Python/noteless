import 'dart:io';

import 'package:app/utils/yaml.dart';
import 'package:app/store/preference_service.dart';
import 'package:yaml/yaml.dart';

import 'package:app/model/note.dart';

const supportedFrontMatterKeys = [
  'title',
  'modified',
  'created',
  'tags',
  'attachments',
  'pinned',
  'favorited',
  'deleted',
  'updated',
];

class PersistentStore {
  static bool get isDendronModeEnabled =>
      (PrefService.getBool('dendron_mode') ?? false);

  static Future<String> readContent(Note note) async {
    if (!note.file.existsSync()) return '';

    String fileContent = await note.file.readAsString();

    String content;

    if (fileContent.trimLeft().startsWith('---')) {
      final doc = loadYaml(fileContent);
      if (doc is YamlMap) {
        // This is a simplified replacement for fm.parse.
        // In a real scenario we'd need to extract the content part.
        // For now, we find the second '---'
        final parts = fileContent.split('---');
        if (parts.length >= 3) {
          content = parts[2].trimLeft();
        } else {
          content = fileContent.trimLeft();
        }
      } else {
        content = fileContent.trimLeft();
      }
    } else {
      content = fileContent.trimLeft();
    }

    if (isDendronModeEnabled) {
      if (!content.startsWith('# ')) {
        content = '# ${note.title}\n\n' + content;
      }
    }

    return content;
  }

  static Future saveNote(Note note, [String? content]) async {
    String? finalContent = content;
    if (finalContent == null) {
      finalContent = await readContent(note);
    }
    if (isDendronModeEnabled) {
      final index = finalContent.indexOf('\n');
      if (index != -1) finalContent = finalContent.substring(index).trimLeft();
    }

    String header = '---\n';
    Map<String, dynamic> data = {};

    data['title'] = note.title;

    if (PrefService.getBool('notes_list_virtual_tags') ?? false) {
      note.tags.removeWhere((s) => s.startsWith('#/'));
    }

    if (!isDendronModeEnabled) {
      if (note.tags.isNotEmpty) data['tags'] = note.tags;
    }

    if (note.attachments.isNotEmpty) data['attachments'] = note.attachments;

    if (note.usesMillis) {
      data['created'] = note.created.millisecondsSinceEpoch;
      data[note.usesUpdatedInsteadOfModified ? 'updated' : 'modified'] =
          note.modified.millisecondsSinceEpoch;
    } else {
      data['created'] = note.created.toIso8601String();
      data[note.usesUpdatedInsteadOfModified ? 'updated' : 'modified'] =
          note.modified.toIso8601String();
    }

    if (note.pinned) data['pinned'] = true;
    if (note.favorited) data['favorited'] = true;
    if (note.deleted) data['deleted'] = true;

    if (note.additionalFrontMatterKeys != null) {
      data.addAll(note.additionalFrontMatterKeys!.cast<String, dynamic>());
    }

    header += toYamlString(data);

    if (!header.endsWith('\n')) header += '\n';

    header += '---\n\n';

    note.file.writeAsStringSync(header + finalContent);
  }

  static Future<Note?> readNote(File file) async {
    if (!file.existsSync()) return null;

    String fileContent = file.readAsStringSync();

    Map<String, dynamic> header = {};

    if (fileContent.trimLeft().startsWith('---')) {
      final doc = loadYaml(fileContent);
      if (doc is YamlMap) {
        header = doc.toMap();
      }
    }

    String title;
    DateTime created;
    DateTime modified;

    title = header['title']?.toString() ?? '';

    if (title.isEmpty) {
      var filename = file.path.split(Platform.pathSeparator).last;
      if (filename.endsWith('.md')) {
        title = filename.substring(0, filename.length - 3);
      } else {
        title = filename;
      }
    }

    if (header['modified'] != null && !isDendronModeEnabled) {
      if (header['modified'] is int) {
        modified = DateTime.fromMillisecondsSinceEpoch(header['modified']);
      } else {
        modified = DateTime.tryParse(header['modified']?.toString() ?? '') ??
            file.lastModifiedSync();
      }
    } else if (header['updated'] != null) {
      if (header['updated'] is int) {
        modified = DateTime.fromMillisecondsSinceEpoch(header['updated']);
      } else {
        modified = DateTime.tryParse(header['updated']?.toString() ?? '') ??
            file.lastModifiedSync();
      }
    } else {
      modified = file.lastModifiedSync();
    }

    var createdVal = header['created'] ?? header['date'];
    if (createdVal != null) {
      if (createdVal is int) {
        created = DateTime.fromMillisecondsSinceEpoch(createdVal);
      } else {
        created = DateTime.tryParse(createdVal.toString()) ?? modified;
      }
    } else {
      created = modified;
    }

    Note note = Note(
      title: title,
      created: created,
      modified: modified,
      file: file,
    );

    if (header['modified'] is int || header['updated'] is int) {
      note.usesMillis = true;
    }
    if (header['updated'] != null) {
      note.usesUpdatedInsteadOfModified = true;
    }

    List<String> extractedTags = [];
    var tagsVal = header['tags'];
    if (tagsVal is List) {
      extractedTags.addAll(tagsVal.map((e) => e.toString()));
    } else if (tagsVal != null) {
      extractedTags.add(tagsVal.toString());
    }

    var catVal = header['category'];
    if (catVal is List) {
      extractedTags.addAll(catVal.map((e) => e.toString()));
    } else if (catVal != null) {
      extractedTags.add(catVal.toString());
    }
    note.tags = extractedTags;
    note.attachments = List<String>.from(
      (header['attachments'] ?? []).cast<String>(),
    );

    note.pinned = header['pinned'] ?? false;
    note.favorited = header['favorited'] ?? false;
    note.deleted = header['deleted'] ?? false;

    if (header.isNotEmpty) {
      note.additionalFrontMatterKeys = Map<String, dynamic>.from(header);
      note.additionalFrontMatterKeys!.removeWhere(
        (key, value) => supportedFrontMatterKeys.contains(key),
      );
    }

    return note;
  }

  static Future deleteNote(Note note) async {
    await note.file.delete();
  }
}

extension YamlMapExtension on YamlMap {
  Map<String, dynamic> toMap() {
    return nodes.map((key, value) {
      return MapEntry(key.toString(), _convertValue(value));
    });
  }

  dynamic _convertValue(dynamic value) {
    if (value is YamlMap) {
      return value.toMap();
    } else if (value is YamlList) {
      return value.map((e) => _convertValue(e)).toList();
    } else {
      return value;
    }
  }
}
