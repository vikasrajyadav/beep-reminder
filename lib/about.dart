// Credits and the license texts of everything the app ships with.
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'widgets.dart';

/// Flutter collects package licenses itself. Bundled files must be added here.
void registerAssetLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Itsycal (beep sound)',
    ], await rootBundle.loadString('assets/licenses/itsycal.txt'));
    // Native Android libraries are not in Flutter's list.
    if (defaultTargetPlatform == TargetPlatform.android) {
      yield LicenseEntryWithLineBreaks(const [
        'Android libraries',
      ], await rootBundle.loadString('assets/licenses/android_libraries.txt'));
    }
  });
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: const CupertinoNavigationBar(middle: Text('About')),
      child: SafeArea(
        child: ListView(
          children: [
            const Section(
              header: 'Credits',
              footer:
                  'The "Beep" sound is from Itsycal by Sanjay Madan, used under '
                  'the MIT License, found through the Calendo project.',
              children: [
                CupertinoListTile(
                  title: Text('Beep sound'),
                  additionalInfo: Text('Sanjay Madan'),
                ),
              ],
            ),
            Section(
              header: 'Legal',
              footer: 'This app collects no data.',
              children: [
                CupertinoListTile(
                  title: const Text('Open Source Licenses'),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute<void>(
                      builder: (_) => const LicensesPage(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Package name to the full text of its licenses.
Future<Map<String, String>> _loadLicenses() async {
  final texts = <String, List<String>>{};
  await for (final entry in LicenseRegistry.licenses) {
    final text = entry.paragraphs.map((p) => p.text).join('\n\n');
    for (final package in entry.packages) {
      texts.putIfAbsent(package, () => []).add(text);
    }
  }
  final names = texts.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {for (final name in names) name: texts[name]!.join('\n\n---\n\n')};
}

class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  final _licenses = _loadLicenses();

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: const CupertinoNavigationBar(middle: Text('Licenses')),
      child: SafeArea(
        child: FutureBuilder(
          future: _licenses,
          builder: (context, snapshot) {
            final licenses = snapshot.data;
            if (licenses == null) {
              return const Center(child: CupertinoActivityIndicator());
            }
            return ListView(
              children: [
                Section(
                  header: '${licenses.length} components',
                  children: [
                    for (final license in licenses.entries)
                      CupertinoListTile(
                        title: Text(license.key),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Navigator.push(
                          context,
                          CupertinoPageRoute<void>(
                            builder: (_) => _LicenseText(
                              name: license.key,
                              text: license.value,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LicenseText extends StatelessWidget {
  const _LicenseText({required this.name, required this.text});

  final String name;
  final String text;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(name)),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Text(text, style: const TextStyle(fontSize: 13)),
        ),
      ),
    );
  }
}
