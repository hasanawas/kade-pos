import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/industries.dart';
import '../data/photo_words.dart';
import '../data/picture_words.dart';
import '../data/pictures.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'ui.dart';

const _drawings = 'Drawings';

/// Every photo and drawing that comes with the app, with a search. Returns the picked one's bytes.
/// Photos that suit [name], the item it is for, come first, then those for the owner's kind of business.
class PictureGallery extends StatefulWidget {
  final String name;
  const PictureGallery({super.key, this.name = ''});
  @override
  State<PictureGallery> createState() => _PictureGalleryState();
}

class _PictureGalleryState extends State<PictureGallery> {
  final search = TextEditingController();

  /// The group shown, or null for all of them.
  String? only;

  late final List<int> forItem = photosFor(widget.name).toSet().toList();
  late final List<int> forBusiness = () {
    final c = context.read<AppState>().config;
    if (c == null) return const <int>[];
    return {
      for (final (_, items) in c.ownReadyList)
        for (final i in items) ...photosFor(i.name).take(2),
    }.toList();
  }();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> pick(String asset) async {
    final b = await rootBundle.load(asset);
    if (mounted) Navigator.pop(context, b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
  }

  /// The headings to show, each with its files. Drawings come after the photos.
  List<(String, List<String>, bool)> _groups() {
    final s = search.text.trim();
    List<String> photos(Iterable<int> ids) => [for (final i in ids) photoAsset(i)];
    if (s.isNotEmpty) {
      // A name such as "Special fish bun" finds a bun, and a Sinhala name finds its item.
      final found = {
        for (final (_, rows) in photoWords)
          for (final (what, ids) in rows)
            if (what.split(', ').any((w) => wordsMatch(s, w)) && hasLatin(s)) ...ids,
        ...photosFor(s),
      };
      final guess = pictureFor(s);
      return [
        ('Photos', photos(found), false),
        (_drawings, [
          for (final (_, pics) in pictureWords)
            for (final p in pics.entries)
              if (p.key == guess || (hasLatin(s) && p.value.split(', ').any((w) => wordsMatch(s, w)))) pictureAsset(p.key),
        ], true),
      ];
    }
    return [
      if (only == null) ...[
        ('For this item', photos(forItem), false),
        ('For your business', photos(forBusiness), false),
      ],
      for (final (name, rows) in photoWords)
        if (only == null || only == name) (name, photos({for (final (_, ids) in rows) ...ids}), false),
      if (only == null || only == _drawings) (_drawings, [for (final (_, pics) in pictureWords) for (final id in pics.keys) pictureAsset(id)], true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups().where((g) => g.$2.isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Choose from Mudalali')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('Search, for example milk'),
              suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.close), onPressed: () => setState(search.clear)),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (search.text.trim().isEmpty)
          SizedBox(
            height: 46,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final g in [null, for (final (name, _) in photoWords) name, _drawings])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(g ?? 'All'), selected: only == g, onSelected: (_) => setState(() => only = g)),
                ),
            ]),
          ),
        Expanded(
          child: groups.isEmpty
              ? const EmptyState(Icons.image_search, 'No picture found. You can take a photo instead.')
              : CustomScrollView(
                  key: ValueKey(only),
                  slivers: [
                    for (final (name, files, drawn) in groups) ...[
                      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brandPrimary)))),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid.builder(
                          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: drawn ? 84 : 124, crossAxisSpacing: 8, mainAxisSpacing: 8),
                          itemCount: files.length,
                          itemBuilder: (_, i) => Material(
                            key: ValueKey('$name ${files[i]}'),
                            color: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE7EDF3))),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => pick(files[i]),
                              child: drawn ? Padding(padding: const EdgeInsets.all(12), child: Image.asset(files[i])) : Ink.image(image: AssetImage(files[i]), fit: BoxFit.cover),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
        ),
      ]),
    );
  }
}

bool hasLatin(String s) => RegExp('[a-zA-Z0-9]').hasMatch(s);

/// Who took each photo, which their licence asks us to show.
class PhotoCredits extends StatefulWidget {
  const PhotoCredits({super.key});
  @override
  State<PhotoCredits> createState() => _PhotoCreditsState();
}

class _PhotoCreditsState extends State<PhotoCredits> {
  late final Future<List<List<String>>> rows = rootBundle.loadString('assets/photos/CREDITS.txt').then((s) => [for (final l in s.trim().split('\n')) l.split('|')]);

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Who took the photos')),
        body: FutureBuilder(
          future: rows,
          builder: (_, s) => ListView.builder(
            itemCount: (s.data?.length ?? 0) + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Thank you to the people who share these photos for everyone to use. We cut each one to a square and made it smaller.', style: TextStyle(height: 1.4)),
                    TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => _open('https://creativecommons.org/licenses/by/2.0/'), child: const Text('Licence: Creative Commons Attribution 2.0 (CC BY 2.0)')),
                  ]),
                );
              }
              final [id, who, title, url] = s.data![i - 1];
              return ListTile(
                leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(photoAsset(int.parse(id)), width: 48, height: 48, fit: BoxFit.cover)),
                title: Text(who),
                subtitle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => _open(url),
              );
            },
          ),
        ),
      );
}
