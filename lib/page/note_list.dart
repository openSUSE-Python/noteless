import 'dart:io';

import 'package:app/model/note.dart';
import 'package:app/page/about.dart';
import 'package:app/page/edit.dart';
import 'package:app/page/settings.dart';
import 'package:app/store/notes.dart';
import 'package:app/store/persistent.dart';
import 'package:app/store/preference_service.dart';
import 'package:flutter/material.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:uuid/uuid.dart';

class NoteListPage extends StatefulWidget {
  final String? filterTag;
  final String? searchText;
  final bool isFirstPage;

  const NoteListPage({
    super.key,
    this.filterTag,
    this.searchText,
    required this.isFirstPage,
  });

  @override
  State<NoteListPage> createState() => _NoteListPageState();
}

class _NoteListPageState extends State<NoteListPage> {
  final NotesStore store = NotesStore();
  final TextEditingController _searchFieldCtrl = TextEditingController();
  final Set<String> _selectedNotes = {};

  bool searching = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    store.currentTag =
        widget.filterTag ?? PrefService.getString('current_tag') ?? '';

    if (widget.searchText != null) {
      _searchFieldCtrl.text = widget.searchText!;
      store.searchText = widget.searchText;
      searching = true;
    }

    store.init();
    _load().then((_) {
      if (!widget.isFirstPage) return;
      final quickActions = QuickActions();
      quickActions.initialize((shortcutType) {
        if (shortcutType == 'action_create_note') createNewNote();
      });
      quickActions.setShortcutItems(<ShortcutItem>[
        const ShortcutItem(
          type: 'action_create_note',
          localizedTitle: 'Create note',
          icon: 'ic_shortcut_add',
        ),
      ]);
    });
  }

  @override
  void dispose() {
    _searchFieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await store.listNotes();
    store.updateTagList();
    store.filterAndSortNotes();
    if (mounted) setState(() {});
  }

  Future<void> _filterAndSortNotes() async {
    store.filterAndSortNotes();
    if (mounted) setState(() {});
  }

  Future<void> _modifyAll(Future<void> Function(Note note) processNote) async {
    Navigator.of(context).pop();
    for (final title in _selectedNotes.toList()) {
      await processNote(store.getNote(title));
    }
    await _filterAndSortNotes();
  }

  Future<void> _refresh() async {
    if ((store.syncMethod ?? '').isEmpty) {
      await _load();
      return;
    }
    setState(() => _syncing = true);
    final result = await store.syncNow();
    if (result != null && mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sync Error'),
          content: Text(result),
          actions: [
            TextButton(
              child: const Text('Ok'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }
    if (mounted) setState(() => _syncing = false);
    await _load();
  }

  Future<bool> _onWillPop() async {
    if (_selectedNotes.isNotEmpty) {
      setState(_selectedNotes.clear);
      return false;
    }
    if (!widget.isFirstPage) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Do you want to exit the app?'),
            actions: [
              TextButton(
                child: const Text('Cancel'),
                onPressed: () => Navigator.of(context).pop(false),
              ),
              TextButton(
                child: const Text('Exit'),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final searchFieldColor =
        Theme.of(context).textTheme.bodyMedium?.color ?? Colors.white;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        appBar: AppBar(
          title: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: searching
                ? TextField(
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: 'Search',
                      labelStyle: TextStyle(color: searchFieldColor),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: searchFieldColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: searchFieldColor),
                      ),
                    ),
                    style: TextStyle(color: searchFieldColor),
                    autofocus: true,
                    cursorColor: searchFieldColor,
                    controller: _searchFieldCtrl,
                    onChanged: (text) {
                      store.searchText = text;
                      _filterAndSortNotes();
                    },
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Noteless'),
                      if (store.currentTag.isNotEmpty)
                        Text(store.currentTag,
                            style: const TextStyle(fontSize: 12)),
                    ],
                  ),
          ),
          actions: [
            if (!searching)
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () {
                  store.searchText = _searchFieldCtrl.text;
                  setState(() => searching = true);
                  _filterAndSortNotes();
                },
              ),
            if (searching)
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  store.searchText = null;
                  _searchFieldCtrl.clear();
                  setState(() => searching = false);
                  _filterAndSortNotes();
                },
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: Scrollbar(
            child: ListView(
              children: [
                if (_syncing) ...[
                  const LinearProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text('Syncing with ${store.syncMethodName}...'),
                  ),
                  Divider(height: 1, color: Colors.grey.shade300),
                ],
                _buildSortRow(),
                Divider(height: 1, color: Colors.grey.shade300),
                for (final note in store.shownNotes) _buildNoteTile(note),
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          child: const Icon(Icons.add),
          onPressed: createNewNote,
        ),
        bottomNavigationBar:
            _selectedNotes.isEmpty ? null : _buildSelectionBar(context),
        drawer: _buildDrawer(context),
      ),
    );
  }

  Widget _buildSortRow() {
    return Row(
      children: [
        const SizedBox(width: 16),
        DropdownButton<String>(
          value: PrefService.getString('sort_key') ?? 'title',
          underline: const SizedBox.shrink(),
          onChanged: (key) {
            if (key == null) return;
            PrefService.setString('sort_key', key);
            _filterAndSortNotes();
          },
          items: const [
            DropdownMenuItem(value: 'title', child: Text('Sort by Title')),
            DropdownMenuItem(
              value: 'date_created',
              child: Text('Sort by Date Created'),
            ),
            DropdownMenuItem(
              value: 'date_modified',
              child: Text('Sort by Date Modified'),
            ),
          ],
        ),
        const Spacer(),
        IconButton(
          icon: Icon(
            (PrefService.getBool('sort_direction_asc') ?? true)
                ? Icons.keyboard_arrow_down
                : Icons.keyboard_arrow_up,
            size: 32,
          ),
          onPressed: () {
            PrefService.setBool(
              'sort_direction_asc',
              !(PrefService.getBool('sort_direction_asc') ?? true),
            );
            _filterAndSortNotes();
          },
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  Widget _buildNoteTile(Note note) {
    return Dismissible(
      key: ValueKey(note.file.path),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.green,
        child: Icon(note.pinned ? MdiIcons.pinOff : MdiIcons.pin,
            color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          if (note.deleted) {
            final delete = await _confirmPermanentDelete();
            if (delete) {
              store.allNotes.remove(note);
              await PersistentStore.deleteNote(note);
              await _filterAndSortNotes();
            }
          } else {
            note.deleted = true;
            await PersistentStore.saveNote(note);
            await _filterAndSortNotes();
          }
        } else {
          note.pinned = !note.pinned;
          await PersistentStore.saveNote(note);
          await _filterAndSortNotes();
        }
        return false;
      },
      child: ListTile(
        selected: _selectedNotes.contains(note.title),
        title: Text(note.title),
        subtitle: store.isDendronModeEnabled
            ? Text(note.file.path.substring(store.notesDir.path.length + 1))
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (note.attachments.isNotEmpty) Icon(MdiIcons.paperclip),
            if (note.favorited) Icon(MdiIcons.star),
            if (note.pinned) Icon(MdiIcons.pin),
            for (final color in const {
              'color/red': Colors.red,
              'color/yellow': Colors.yellow,
              'color/green': Colors.green,
              'color/blue': Colors.blue,
            }.entries)
              if (note.tags.contains(color.key))
                Container(color: color.value, width: 5),
          ],
        ),
        onTap: () async {
          if (_selectedNotes.isNotEmpty) {
            _toggleSelection(note);
            return;
          }

          await Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => EditPage(note, store)),
          );
          await _filterAndSortNotes();
        },
        onLongPress: () => _toggleSelection(note),
      ),
    );
  }

  void _toggleSelection(Note note) {
    setState(() {
      if (_selectedNotes.contains(note.title)) {
        _selectedNotes.remove(note.title);
      } else {
        _selectedNotes.add(note.title);
      }
    });
  }

  Future<bool> _confirmPermanentDelete() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Do you really want to delete this note?'),
            content: const Text('This will delete it permanently.'),
            actions: [
              TextButton(
                child: const Text('Cancel'),
                onPressed: () => Navigator.of(context).pop(false),
              ),
              TextButton(
                child: const Text('Delete'),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _buildSelectionBar(BuildContext context) {
    return BottomAppBar(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_selectedNotes.length} note${_selectedNotes.length > 1 ? 's' : ''} selected',
                  ),
                  Row(
                    children: [
                      TextButton(
                        child: const Text('ALL'),
                        onPressed: () {
                          setState(() {
                            _selectedNotes.addAll(
                              store.shownNotes.map((note) => note.title),
                            );
                          });
                        },
                      ),
                      TextButton(
                        child: const Text('NONE'),
                        onPressed: () => setState(_selectedNotes.clear),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(MdiIcons.star),
              onPressed: () => _showBulkFavoriteDialog(),
            ),
            IconButton(
              icon: Icon(MdiIcons.pin),
              onPressed: () => _showBulkPinDialog(),
            ),
            IconButton(
              icon: Icon(MdiIcons.tag),
              onPressed: () => _showBulkTagsDialog(),
            ),
            IconButton(
              icon: Icon(MdiIcons.delete),
              onPressed: () => _showBulkDeleteDialog(),
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkFavoriteDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Favorite'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(MdiIcons.star),
              title: const Text('Favorite selected'),
              onTap: () => _modifyAll((note) async {
                note.favorited = true;
                await PersistentStore.saveNote(note);
              }),
            ),
            ListTile(
              leading: Icon(MdiIcons.starOff),
              title: const Text('Unfavorite selected'),
              onTap: () => _modifyAll((note) async {
                note.favorited = false;
                await PersistentStore.saveNote(note);
              }),
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkPinDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(MdiIcons.pin),
              title: const Text('Pin selected'),
              onTap: () => _modifyAll((note) async {
                note.pinned = true;
                await PersistentStore.saveNote(note);
              }),
            ),
            ListTile(
              leading: Icon(MdiIcons.pinOff),
              title: const Text('Unpin selected'),
              onTap: () => _modifyAll((note) async {
                note.pinned = false;
                await PersistentStore.saveNote(note);
              }),
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkTagsDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tags'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(MdiIcons.tagPlus),
              title: const Text('Add Tag to selected notes'),
              onTap: _addTagToSelected,
            ),
            ListTile(
              leading: Icon(MdiIcons.tagMinus),
              title: const Text('Remove Tag from selected notes'),
              onTap: _removeTagFromSelected,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addTagToSelected() async {
    final ctrl = TextEditingController();
    final newTag = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Tag'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          onSubmitted: Navigator.of(context).pop,
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          TextButton(
            child: const Text('Add'),
            onPressed: () => Navigator.of(context).pop(ctrl.text),
          ),
        ],
      ),
    );
    if ((newTag ?? '').isEmpty) return;
    await _modifyAll((note) async {
      note.tags.add(newTag!);
      await PersistentStore.saveNote(note);
    });
    store.updateTagList();
  }

  Future<void> _removeTagFromSelected() async {
    final tags = <String>{};
    for (final title in _selectedNotes) {
      tags.addAll(store.getNote(title).tags);
    }
    final tagToRemove = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose Tag to remove'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final tag in tags)
                ListTile(
                  title: Text(tag),
                  onTap: () => Navigator.of(context).pop(tag),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    if ((tagToRemove ?? '').isEmpty) return;
    await _modifyAll((note) async {
      note.tags.remove(tagToRemove);
      await PersistentStore.saveNote(note);
    });
    store.updateTagList();
  }

  void _showBulkDeleteDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete selected'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(MdiIcons.delete),
              title: const Text('Move to trash'),
              onTap: () => _modifyAll((note) async {
                note.deleted = true;
                await PersistentStore.saveNote(note);
              }),
            ),
            ListTile(
              leading: Icon(MdiIcons.deleteRestore),
              title: const Text('Restore from trash'),
              onTap: () => _modifyAll((note) async {
                note.deleted = false;
                await PersistentStore.saveNote(note);
              }),
            ),
            ListTile(
              leading: Icon(MdiIcons.deleteForever),
              title: const Text('Delete forever'),
              onTap: () async {
                if (!await _confirmPermanentDelete()) return;
                await _modifyAll((note) async {
                  store.allNotes.remove(note);
                  await PersistentStore.deleteNote(note);
                  _selectedNotes.remove(note.title);
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: ListView(
        children: [
          ListTile(
            title: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) {
                if (!snap.hasData) return const SizedBox.shrink();
                final info = snap.data!;
                return Text('${info.appName} ${info.version}');
              },
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.info),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => AboutPage(store)),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.settings),
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (context) => SettingsPage(store)),
                    );
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
          const Divider(),
          TagDropdown(
            '',
            store,
            _applyDrawerFilter,
            icon: MdiIcons.noteText,
            displayTag: 'All Notes',
            hasSubTags: false,
          ),
          TagDropdown(
            'Favorites',
            store,
            _applyDrawerFilter,
            icon: MdiIcons.star,
            hasSubTags: false,
          ),
          for (final tag in store.rootTags)
            TagDropdown(
              tag,
              store,
              _applyDrawerFilter,
              foldedByDefault: !['Notebooks'].contains(tag),
            ),
          TagDropdown(
            'Untagged',
            store,
            _applyDrawerFilter,
            icon: MdiIcons.labelOff,
            hasSubTags: false,
          ),
          TagDropdown(
            'Trash',
            store,
            _applyDrawerFilter,
            icon: Icons.delete,
          ),
        ],
      ),
    );
  }

  void _applyDrawerFilter() {
    Navigator.of(context).pop();
    _filterAndSortNotes();
  }

  Future<void> createNewNote([String content = '']) async {
    var title = 'Untitled';
    var i = 1;
    while (store.allNotes.any((note) => note.title == title)) {
      i++;
      title = 'Untitled ($i)';
    }

    final newNote = Note(
      title: title,
      created: DateTime.now(),
      modified: DateTime.now(),
      file: File('${store.notesDir.path}/$title.md'),
    );

    if (store.isDendronModeEnabled) {
      newNote.usesMillis = true;
      newNote.usesUpdatedInsteadOfModified = true;
      newNote.additionalFrontMatterKeys = {'id': const Uuid().v4(), 'desc': ''};
    }

    store.allNotes.add(newNote);
    PrefService.setBool('editor_mode_switcher_is_preview', false);
    await PersistentStore.saveNote(newNote, '# ${newNote.title}\n\n$content');

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EditPage(newNote, store, autofocus: true),
      ),
    );
    await _filterAndSortNotes();
  }
}

class TagDropdown extends StatefulWidget {
  final String tag;
  final NotesStore store;
  final VoidCallback apply;
  final IconData? icon;
  final bool foldedByDefault;
  final String? displayTag;
  final bool? hasSubTags;

  const TagDropdown(
    this.tag,
    this.store,
    this.apply, {
    super.key,
    this.icon,
    this.foldedByDefault = true,
    this.displayTag,
    this.hasSubTags,
  });

  @override
  State<TagDropdown> createState() => _TagDropdownState();
}

class _TagDropdownState extends State<TagDropdown> {
  NotesStore get store => widget.store;

  late bool _folded;
  late bool _hasSubTags;
  late bool _isSelected;

  @override
  void initState() {
    super.initState();
    _hasSubTags = widget.hasSubTags ?? store.getSubTags(widget.tag).isNotEmpty;
    _isSelected = store.currentTag == widget.tag;
    _folded = widget.foldedByDefault;
    if (widget.tag.isNotEmpty && store.currentTag.startsWith(widget.tag)) {
      _folded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedColor = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: widget.icon != null
              ? Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Icon(
                    widget.icon,
                    color: _isSelected ? selectedColor : null,
                  ),
                )
              : _hasSubTags
                  ? InkWell(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Icon(
                          _folded
                              ? MdiIcons.chevronRight
                              : MdiIcons.chevronDown,
                          color: _isSelected ? selectedColor : null,
                        ),
                      ),
                      onTap: () => setState(() => _folded = !_folded),
                    )
                  : const Padding(padding: EdgeInsets.all(8.0)),
          title: Text(
            widget.displayTag ?? widget.tag.split('/').last,
            style: _isSelected ? TextStyle(color: selectedColor) : null,
          ),
          trailing: Text(
            store.countNotesWithTag(store.allNotes, widget.tag).toString(),
            style: _isSelected ? TextStyle(color: selectedColor) : null,
          ),
          onTap: () {
            store.currentTag = widget.tag;
            widget.apply();
          },
        ),
        if (_hasSubTags && !_folded)
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final subTag in store.getSubTags(widget.tag))
                  TagDropdown('${widget.tag}/$subTag', store, widget.apply),
              ],
            ),
          ),
      ],
    );
  }
}
