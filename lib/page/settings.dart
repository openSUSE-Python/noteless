import 'dart:io';
import 'dart:math';

import 'package:app/provider/theme.dart';
import 'package:app/store/notes.dart';
import 'package:app/store/preference_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatefulWidget {
  final NotesStore store;

  const SettingsPage(this.store, {super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  NotesStore get store => widget.store;

  @override
  void initState() {
    PrefService.setDefaultValues({
      'sync': '',
      'sync_webdav_host': '',
      'sync_webdav_path': '',
      'sync_webdav_username': '',
      'sync_webdav_password': '',
      'theme': 'light',
      'search_content': true,
      'editor_mode_switcher': true,
      'editor_pair_brackets': false,
      'notes_list_virtual_tags': false,
      'debug_logs_sync': false,
      'editor_auto_save': false,
      'dendron_mode': false,
      'sort_tags_in_sidebar': true,
      'single_line_break_syntax': false,
      'auto_bullet_points': false,
      'sort_direction_asc': true,
      'sort_key': 'title',
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: <Widget>[
          const _PreferenceTitle('Theme'),
          _RadioPreference(
            title: 'Light',
            value: 'light',
            groupKey: 'theme',
            onSelect: () => Provider.of<ThemeNotifier>(
              context,
              listen: false,
            ).updateTheme('light'),
          ),
          _RadioPreference(
            title: 'Dark',
            value: 'dark',
            groupKey: 'theme',
            onSelect: () => Provider.of<ThemeNotifier>(
              context,
              listen: false,
            ).updateTheme('dark'),
          ),
          _RadioPreference(
            title: 'Black / AMOLED',
            value: 'black',
            groupKey: 'theme',
            onSelect: () => Provider.of<ThemeNotifier>(
              context,
              listen: false,
            ).updateTheme('black'),
          ),
          ListTile(
            title: const Text('Accent Color'),
            trailing: Padding(
              padding: const EdgeInsets.only(right: 9, left: 9),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(),
                  color: Color(PrefService.getInt('theme_color') ?? 0xff21d885),
                ),
                child: const SizedBox(width: 28, height: 28),
              ),
            ),
            onTap: () async {
              final color = await showDialog<Color>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Select accent color'),
                  content: SizedBox(
                    width: MediaQuery.of(context).size.width * .7,
                    child: GridView.count(
                      crossAxisCount: 5,
                      shrinkWrap: true,
                      children: [
                        for (Color color in [
                          const Color(0xff21d885),
                          ...Colors.primaries,
                          ...Colors.accents,
                        ])
                          InkWell(
                            child: Container(
                              margin: const EdgeInsets.all(5),
                              color: color,
                            ),
                            onTap: () => Navigator.of(context).pop(color),
                          ),
                      ],
                    ),
                  ),
                  actions: <Widget>[
                    TextButton(
                      child: const Text('Cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              );
              if (color != null) {
                PrefService.setInt('theme_color', color.value);
                Provider.of<ThemeNotifier>(context, listen: false).accentColor =
                    color;
                setState(() {});
              }
            },
          ),
          if (Platform.isAndroid) ...[
            const _PreferenceTitle('Data Directory'),
            _SwitchPreference(
              title: 'Use external storage',
              keyName: 'notable_external_directory_enabled',
              onChange: () async {
                if (PrefService.getString('notable_external_directory') ==
                    null) {
                  final dir = await getExternalStorageDirectory();
                  if (dir != null) {
                    PrefService.setString(
                      'notable_external_directory',
                      dir.path,
                    );
                  }
                }
                await _reloadNotes();
              },
            ),
            if (PrefService.getBool('notable_external_directory_enabled') ??
                false)
              ListTile(
                title: const Text('Location'),
                subtitle: Text(
                  PrefService.getString('notable_external_directory') ?? '',
                ),
                onTap: () async {
                  final dirStr = await _pickExternalDir();
                  if (dirStr == null) return;
                  showDialog(
                    context: context,
                    builder: (context) => const AlertDialog(
                      title: ListTile(
                        leading: CircularProgressIndicator(),
                        title: Text('Processing files...'),
                      ),
                    ),
                    barrierDismissible: false,
                  );
                  PrefService.setString('notable_external_directory', dirStr);
                  await _reloadNotes();
                  if (mounted) Navigator.of(context).pop();
                },
              ),
          ],
          const _PreferenceTitle('Editor'),
          _SwitchPreference(title: 'Auto Save', keyName: 'editor_auto_save'),
          _SwitchPreference(
            title: 'Use Mode Switcher',
            keyName: 'editor_mode_switcher',
          ),
          _SwitchPreference(
            title: 'Pair Brackets/Quotes',
            keyName: 'editor_pair_brackets',
          ),
          const _PreferenceTitle('Search'),
          _SwitchPreference(
            title: 'Search content of notes',
            keyName: 'search_content',
          ),
          const _PreferenceTitle('Tags'),
          _SwitchPreference(
            title: 'Sort tags alphabetically in the sidebar',
            keyName: 'sort_tags_in_sidebar',
          ),
          const _PreferenceTitle('Preview'),
          _SwitchPreference(
            title: 'Enable single line break syntax',
            keyName: 'single_line_break_syntax',
            subtitle:
                'When enabled, single line breaks are rendered as real line breaks',
          ),
          const _PreferenceTitle('More'),
          ListTile(
            title: const Text('Recreate tutorial notes'),
            onTap: () async {
              final recreate =
                  await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text(
                        'Do you want to recreate the tutorial notes and attachments?',
                      ),
                      actions: <Widget>[
                        TextButton(
                          child: const Text('Cancel'),
                          onPressed: () => Navigator.of(context).pop(false),
                        ),
                        TextButton(
                          child: const Text('Recreate'),
                          onPressed: () => Navigator.of(context).pop(true),
                        ),
                      ],
                    ),
                  ) ??
                  false;
              if (recreate) {
                await store.createTutorialNotes();
                await store.createTutorialAttachments();
                await _reloadNotes();
              }
            },
          ),
          const _PreferenceTitle('Experimental'),
          _SwitchPreference(
            title: 'Enable Dendron support',
            keyName: 'dendron_mode',
            subtitle: 'Dendron is a VSCode-based note-taking tool',
            onChange: _reloadNotes,
          ),
          _SwitchPreference(
            title: 'Automatic bullet points',
            keyName: 'auto_bullet_points',
            subtitle:
                'Adds a bullet point to a new line if the line before it had one',
          ),
          _SwitchPreference(
            title: 'Show virtual tags',
            keyName: 'notes_list_virtual_tags',
            subtitle:
                'Adds a virtual tag (#/path) to notes which are in a subdirectory',
          ),
        ],
      ),
    );
  }

  Future<void> _reloadNotes() async {
    await store.listNotes();
    store.filterAndSortNotes();
    store.updateTagList();
    if (mounted) setState(() {});
  }

  Future<String?> _pickExternalDir() async {
    if (!await Permission.storage.request().isGranted) return null;

    final dir = await FilePicker.platform.getDirectoryPath();
    if ((dir ?? '').isNotEmpty && await _checkIfDirectoryIsWritable(dir!)) {
      return dir;
    }

    if ((await Permission.storage.request()).isDenied) return null;

    final externalDir = await getExternalStorageDirectory();
    if (externalDir != null &&
        await _checkIfDirectoryIsWritable(externalDir.path)) {
      return externalDir.path;
    }
    return null;
  }

  Future<bool> _checkIfDirectoryIsWritable(String path) async {
    final testFile = File('$path/${Random().nextInt(1000000)}');
    try {
      await testFile.create(recursive: true);
      await testFile.writeAsString('This is only a test file, please ignore.');
      await testFile.delete();
    } catch (e) {
      return false;
    }
    return true;
  }
}

class _PreferenceTitle extends StatelessWidget {
  final String title;

  const _PreferenceTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _SwitchPreference extends StatefulWidget {
  final String title;
  final String keyName;
  final String? subtitle;
  final Future<void> Function()? onChange;

  const _SwitchPreference({
    required this.title,
    required this.keyName,
    this.subtitle,
    this.onChange,
  });

  @override
  State<_SwitchPreference> createState() => _SwitchPreferenceState();
}

class _SwitchPreferenceState extends State<_SwitchPreference> {
  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(widget.title),
      subtitle: widget.subtitle == null ? null : Text(widget.subtitle!),
      value: PrefService.getBool(widget.keyName) ?? false,
      onChanged: (value) async {
        await PrefService.setBool(widget.keyName, value);
        if (widget.onChange != null) await widget.onChange!();
        if (mounted) setState(() {});
      },
    );
  }
}

class _RadioPreference extends StatelessWidget {
  final String title;
  final String value;
  final String groupKey;
  final VoidCallback? onSelect;

  const _RadioPreference({
    required this.title,
    required this.value,
    required this.groupKey,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return RadioListTile<String>(
      title: Text(title),
      value: value,
      groupValue: PrefService.getString(groupKey),
      onChanged: (value) {
        if (value == null) return;
        PrefService.setString(groupKey, value);
        onSelect?.call();
      },
    );
  }
}
