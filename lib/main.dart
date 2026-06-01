import 'package:app/page/note_list.dart';
import 'package:app/provider/theme.dart';
import 'package:app/store/preference_service.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await PrefService.init(prefix: 'pref_');
  Intl.defaultLocale = 'en_US';

  if (defaultTargetPlatform == TargetPlatform.android) {
    androidDeviceInfo = await DeviceInfoPlugin().androidInfo;
    if ((androidDeviceInfo?.version.sdkInt ?? 0) < 20) {
      previewFeatureEnabled = false;
    }
  }

  runApp(
    ChangeNotifierProvider<ThemeNotifier>(
      create: (_) => ThemeNotifier(),
      child: const App(),
    ),
  );
}

AndroidDeviceInfo? androidDeviceInfo;
bool previewFeatureEnabled = true;

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Noteless',
      theme: Provider.of<ThemeNotifier>(context).currentThemeData,
      home: NoteListPage(isFirstPage: true),
    );
  }
}
