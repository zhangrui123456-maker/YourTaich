import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/brand_mark.dart';

class AboutPage extends StatelessWidget {
  final Strings strings;
  const AboutPage({super.key, required this.strings});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppPage(
      title: strings.t('about.title'),
      children: [
        const SizedBox(height: 8),
        Center(child: const BrandMark(size: 64)),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'YourTaich',
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final version = snapshot.data?.version ?? '0.1.0';
              final build = snapshot.data?.buildNumber;
              return Text(
                '${strings.t('about.version')} $version${build == null || build.isEmpty ? '' : ' ($build)'}',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
              );
            },
          ),
        ),
        const SizedBox(height: 22),
        Text(strings.t('about.body'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        Text(strings.t('about.license'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 22),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.code_rounded,
              title: strings.t('about.source'),
              subtitle: 'AGPL-3.0 · corresponding source',
              onTap: () => launchUrl(
                Uri.parse('https://github.com/zhangrui123456-maker/YourTaich'),
                mode: LaunchMode.externalApplication,
              ),
            ),
            SettingsTile(
              icon: Icons.hub_rounded,
              title: strings.t('about.upstream'),
              subtitle: 'github.com/amosblomqvist/learnharness',
              onTap: () => launchUrl(
                Uri.parse('https://github.com/amosblomqvist/learnharness'),
                mode: LaunchMode.externalApplication,
              ),
            ),
            SettingsTile(
              icon: Icons.description_outlined,
              title: 'Open-source licenses',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'YourTaich',
                applicationLegalese:
                    'YourTaich is a port of LearnHarness (AGPL-3.0-only). LearnHarness © Amos Blomqvist and contributors. YourTaich modifications © YourTaich contributors.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'YourTaich is not endorsed by the LearnHarness authors. The name and marks of LearnHarness belong to their owners.',
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5),
        ),
        const SizedBox(height: 26),
        Center(
          child: Text(
            'Made for learning, one reasoning step at a time.',
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
