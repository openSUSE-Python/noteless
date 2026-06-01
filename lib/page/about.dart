import 'package:flutter/material.dart';
import 'package:app/store/notes.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AboutPage extends StatefulWidget {
  final NotesStore store;
  const AboutPage(this.store, {super.key});
  @override
  _AboutPageState createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) {
                if (!snap.hasData) return const SizedBox.shrink();
                PackageInfo info = snap.data!;
                return Column(
                  children: <Widget>[
                    Text('${info.appName}'),
                    Text('${info.packageName}'),
                    const SizedBox(height: 8),
                    Text('Version ${info.version}'),
                    Text('Build ${info.buildNumber}'),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              child: const Text('GitHub Repo'),
              onPressed: () async {
                final url = Uri.parse('https://github.com/redsolver/noteless');
                if (await canLaunchUrl(url)) {
                  await launchUrl(url);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
