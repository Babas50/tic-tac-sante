import 'package:flutter_test/flutter_test.dart';
import 'package:rappel_medicaments/core/updater.dart';

Map<String, dynamic> release({String tag = 'v1.2.0-build27', bool apk = true}) => {
      'tag_name': tag,
      'published_at': '2026-12-18T11:11:47Z',
      'body': 'Téléchargez **tic-tac-sante.apk** ci-dessous.\n\n'
          'Modifications : Merge pull request #9 from Babas50/claude/x\n\n'
          'Écran du jour : prises faites sur une ligne\n',
      'assets': [
        if (apk)
          {
            'name': 'tic-tac-sante.apk',
            'size': 60945618,
            'browser_download_url':
                'https://github.com/Babas50/tic-tac-sante/releases/download/v1.2.0-build27/tic-tac-sante.apk',
          },
      ],
    };

void main() {
  test('numéro et nom de version lus dans l\'étiquette', () {
    expect(buildFromTag('v1.2.0-build27'), 27);
    expect(buildFromTag('v1.2.0'), isNull);
    expect(nameFromTag('v1.2.0-build27'), '1.2.0');
  });

  test('résumé des modifications sans la ligne « Merge pull request »', () {
    expect(changesFromBody(release()['body'] as String), 'Écran du jour : prises faites sur une ligne');
    expect(changesFromBody('Modifications : Corrige le PDF'), 'Corrige le PDF');
    expect(changesFromBody('Rien'), '');
  });

  test('Release GitHub interprétée et comparée à la version installée', () {
    final r = parseRelease(release());
    expect(r.build, 27);
    expect(r.name, '1.2.0');
    expect(r.apkSize, 60945618);
    expect(r.apkUrl, endsWith('/tic-tac-sante.apk'));
    expect(r.isNewerThan(const InstalledVersion('1.2.0', 25)), isTrue);
    expect(r.isNewerThan(const InstalledVersion('1.2.0', 27)), isFalse);
    expect(r.isNewerThan(const InstalledVersion('1.2.0', 28)), isFalse);
  });

  test('Release sans APK ou sans numéro de build refusée', () {
    expect(() => parseRelease(release(apk: false)), throwsFormatException);
    expect(() => parseRelease(release(tag: 'v1.2.0')), throwsFormatException);
  });
}
