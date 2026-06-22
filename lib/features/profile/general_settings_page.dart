import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/media/media_settings_service.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';
import '../cafeteria/cafeteria_sync_page.dart';

class GeneralSettingsPage extends StatefulWidget {
  const GeneralSettingsPage({super.key});

  @override
  State<GeneralSettingsPage> createState() => _GeneralSettingsPageState();
}

class _GeneralSettingsPageState extends State<GeneralSettingsPage> {
  bool autoDownloadMedia = true;
  bool wifiOnlyDownloads = true;
  bool savePhotosVideosToGallery = false;
  String language = 'Turkce';
  String weekStarts = 'Pazartesi';

  @override
  void initState() {
    super.initState();
    _loadMediaSettings();
  }

  Future<void> _loadMediaSettings() async {
    final settings = await MediaSettingsService.load();
    if (!mounted) return;
    setState(() {
      autoDownloadMedia = settings.autoDownloadMedia;
      wifiOnlyDownloads = settings.wifiOnlyDownloads;
      savePhotosVideosToGallery = settings.savePhotosVideosToGallery;
    });
  }

  @override
  Widget build(BuildContext context) {
    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 28, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Genel Ayarlar',
                  subtitle:
                      'Kampüs uygulamasinin temel davranislarini kişilestir.',
                  badges: [HeroCardBadge(label: 'Uygulama tercihleri')],
                ),
                const SizedBox(height: 18),
                _toggle(context, 'Medyayi otomatik indir', autoDownloadMedia, (
                  value,
                ) async {
                  setState(() => autoDownloadMedia = value);
                  await MediaSettingsService.setAutoDownloadMedia(value);
                }),
                const SizedBox(height: 10),
                _toggle(context, 'Sadece Wi-Fi ile indir', wifiOnlyDownloads, (
                  value,
                ) async {
                  setState(() => wifiOnlyDownloads = value);
                  await MediaSettingsService.setWifiOnlyDownloads(value);
                }),
                const SizedBox(height: 10),
                _toggle(
                  context,
                  'Foto ve videolari galeriye kaydet',
                  savePhotosVideosToGallery,
                  (value) async {
                    setState(() => savePhotosVideosToGallery = value);
                    await MediaSettingsService.setSavePhotosVideosToGallery(
                      value,
                    );
                  },
                ),
                const SizedBox(height: 10),
                _dropdown(context, 'Dil', language, const [
                  'Turkce',
                  'English',
                ], (value) => setState(() => language = value!)),
                const SizedBox(height: 10),
                _dropdown(
                  context,
                  'Hafta baslangici',
                  weekStarts,
                  const ['Pazartesi', 'Pazar'],
                  (value) => setState(() => weekStarts = value!),
                ),
                const SizedBox(height: 10),
                _actionButton(
                  context,
                  'Yemekhane Menülerini Güncelle',
                  CupertinoIcons.square_favorites_fill,
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CafeteriaSyncPage(),
                      ),
                    );
                  },
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggle(
    BuildContext context,
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return GlassCard(
      child: Row(
        children: [
          const Icon(CupertinoIcons.settings),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _dropdown(
    BuildContext context,
    String title,
    String current,
    List<String> values,
    ValueChanged<String?> onChanged,
  ) {
    return GlassCard(
      child: Row(
        children: [
          const Icon(CupertinoIcons.gear_alt_fill),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          DropdownButton<String>(
            value: current,
            underline: const SizedBox.shrink(),
            items: values
                .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            const Icon(CupertinoIcons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
