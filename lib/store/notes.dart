import 'dart:io';

import 'package:app/data/samples.dart';
import 'package:app/model/note.dart';
import 'package:app/store/persistent.dart';
import 'package:app/store/preference_service.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

class NotesStore {
  String get subDirectoryNotes => isDendronModeEnabled ? '' : '/notes';
  String get subDirectoryAttachments =>
      isDendronModeEnabled ? '/assets' : '/attachments';

  bool get isDendronModeEnabled => PrefService.getBool('dendron_mode') ?? false;

  late Directory notesDir;
  late Directory attachmentsDir;
  late Directory applicationDocumentsDirectory;

  String? searchText;
  String? syncMethod;

  final List<Note> allNotes = [];
  List<Note> shownNotes = [];
  Set<String> allTags = {};
  List<String> rootTags = [];

  String currTag = '';

  String get syncMethodName => syncMethod == 'webdav' ? 'WebDav' : 'No';

  String get currentTag => currTag;

  set currentTag(String newTag) {
    currTag = newTag;
    PrefService.setString('current_tag', newTag);
  }

  void init() {
    syncMethod = PrefService.getString('sync') ?? '';
  }

  Future<void> createTutorialNotes() async {
    for (final fileName in Samples.tutorialNotes) {
      File('${notesDir.path}/$fileName').writeAsStringSync(
        await rootBundle.loadString('assets/tutorial/notes/$fileName'),
      );
    }
  }

  Future<void> createTutorialAttachments() async {
    for (final fileName in Samples.tutorialAttachments) {
      File('${attachmentsDir.path}/$fileName').writeAsBytesSync(
        (await rootBundle.load('assets/tutorial/attachments/$fileName'))
            .buffer
            .asUint8List(),
      );
    }
  }

  Future<void> listNotes() async {
    applicationDocumentsDirectory = await getApplicationDocumentsDirectory();

    final directory =
        (PrefService.getBool('notable_external_directory_enabled') ?? false)
            ? Directory(
                PrefService.getString('notable_external_directory') ?? '')
            : applicationDocumentsDirectory;

    PrefService.setString('notable_directory', directory.path);

    notesDir = Directory('${directory.path}$subDirectoryNotes');
    PrefService.setString('notable_notes_directory', notesDir.path);

    if (!notesDir.existsSync()) {
      notesDir.createSync(recursive: true);
      if (!isDendronModeEnabled) await createTutorialNotes();
    }

    attachmentsDir = Directory('${directory.path}$subDirectoryAttachments');
    PrefService.setString('notable_attachments_directory', attachmentsDir.path);

    if (!attachmentsDir.existsSync()) {
      attachmentsDir.createSync(recursive: true);
      if (!isDendronModeEnabled) await createTutorialAttachments();
    }

    allNotes.clear();
    await _listNotesInFolder('');
  }

  Future<void> _listNotesInFolder(
    String dir, {
    bool isSubDirectory = false,
  }) async {
    await for (final entity in Directory('${notesDir.path}$dir').list()) {
      if (entity is File) {
        try {
          if (isDendronModeEnabled && !entity.path.endsWith('.md')) continue;

          final note = await PersistentStore.readNote(entity);
          if (note == null) continue;

          if ((PrefService.getBool('notes_list_virtual_tags') ?? false) &&
              isSubDirectory) {
            note.tags.add('#$dir');
          }

          if (isDendronModeEnabled) {
            var path = entity.path.substring(
              notesDir.path.length,
              entity.path.length - 3,
            );
            while (path.startsWith('/')) {
              path = path.substring(1);
            }
            note.tags.add(path.replaceAll('.', '/'));
          }

          allNotes.add(note);
        } catch (e) {
          allNotes.add(
            Note(
              title:
                  'ERROR - "$e" on parsing "${entity.path.split('/notes/').last}"',
              created: DateTime.now(),
              modified: DateTime.now(),
              file: entity,
            )
              ..tags = ['ERROR']
              ..pinned = true
              ..favorited = true,
          );
        }
      } else if (entity is Directory) {
        final dirName = entity.path.split(Platform.pathSeparator).last;
        if (dirName.startsWith('.')) continue;
        if (entity.path.startsWith(attachmentsDir.path)) continue;

        await _listNotesInFolder('$dir/$dirName', isSubDirectory: true);
      }
    }
  }

  void updateTagList() {
    allTags = {
      for (final note in allNotes)
        for (final tag in note.tags) tag,
    };

    rootTags = allTags.map((tag) => tag.split('/').first).toSet().toList()
      ..sort();
  }

  List<String> getSubTags(String forTag) {
    final subTags = allTags
        .where((tag) => tag.startsWith(forTag) && tag != forTag)
        .map((tag) => tag.replaceFirst('$forTag/', '').split('/').first)
        .toSet()
        .toList();

    if (PrefService.getBool('sort_tags_in_sidebar') ?? true) subTags.sort();
    return subTags;
  }

  void filterAndSortNotes() {
    shownNotes = _filterByTag(allNotes, currentTag);

    final query = searchText;
    if (query != null && query.isNotEmpty) {
      final keywords = query.split(' ').map((s) => s.toLowerCase()).toList();

      if (PrefService.getBool('search_content') ?? true) {
        shownNotes.retainWhere((note) {
          final content = note.file.readAsStringSync().toLowerCase();
          return keywords.every(content.contains);
        });
      } else {
        shownNotes.retainWhere((note) {
          final title = note.title.toLowerCase();
          return keywords.every(title.contains);
        });
      }
    }

    shownNotes.sort((a, b) {
      if (a.pinned ^ b.pinned) return a.pinned ? -1 : 1;

      final value = switch (PrefService.getString('sort_key') ?? 'title') {
        'date_created' => a.created.compareTo(b.created),
        'date_modified' => a.modified.compareTo(b.modified),
        _ => a.title.compareTo(b.title),
      };

      return (PrefService.getBool('sort_direction_asc') ?? true)
          ? value
          : -value;
    });
  }

  List<Note> _filterByTag(List<Note> notes, String cTag) {
    return notes.where((note) => note.hasTag(cTag)).toList();
  }

  int countNotesWithTag(List<Note> notes, String tag) {
    return notes.where((note) => note.hasTag(tag)).length;
  }

  Future<String?> syncNow() async {
    return null;
  }

  Note getNote(String title) {
    return allNotes.firstWhere((note) => note.title == title);
  }
}
