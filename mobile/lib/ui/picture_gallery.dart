import 'package:flutter/services.dart';

import '../data/picture_words.dart';
import '../data/pictures.dart';
import 'common.dart';
import 'ui.dart';

/// Every picture that comes with the app, with a search. Returns the picked one's bytes.
class PictureGallery extends StatefulWidget {
  const PictureGallery({super.key});
  @override
  State<PictureGallery> createState() => _PictureGalleryState();
}

class _PictureGalleryState extends State<PictureGallery> {
  String q = '';

  Future<void> pick(String id) async {
    final b = await rootBundle.load(pictureAsset(id));
    if (mounted) Navigator.pop(context, b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
  }

  @override
  Widget build(BuildContext context) {
    final s = q.trim().toLowerCase();
    // A word that names an item, such as "samosa", finds its picture even when it is not in the list of words.
    final guess = s.isEmpty ? null : pictureFor(s);
    final groups = [
      for (final (name, pics) in pictureWords)
        (name, [for (final p in pics.entries) if (s.isEmpty || p.key == guess || p.value.contains(s)) p.key]),
    ].where((g) => g.$2.isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a picture')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('Search, for example milk')),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        Expanded(
          child: groups.isEmpty
              ? const EmptyState(Icons.image_search, 'No picture found. You can take a photo instead.')
              : CustomScrollView(slivers: [
                  for (final (name, ids) in groups) ...[
                    SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brandPrimary)))),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid.builder(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 84, crossAxisSpacing: 10, mainAxisSpacing: 10),
                        itemCount: ids.length,
                        itemBuilder: (_, i) => Material(
                          key: ValueKey('picture-${ids[i]}'),
                          color: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE7EDF3))),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(onTap: () => pick(ids[i]), child: Padding(padding: const EdgeInsets.all(12), child: Image.asset(pictureAsset(ids[i])))),
                        ),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ]),
        ),
      ]),
    );
  }
}
