import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import '../data/pictures.dart';
import 'picture_gallery.dart';
import 'ui.dart';

/// Takes a photo with the camera or picks one from the gallery, made small enough
/// to keep the phone's database light (about 600 pixels, JPEG).
/// [name] is the item it is for, so photos that suit it come first.
Future<Uint8List?> pickPhoto(BuildContext context, {bool canRemove = false, String name = ''}) async {
  final source = await showModalBottomSheet<Object>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.collections), title: const Text('Choose from Mudalali'), subtitle: const Text('Photos of many things, ready to use'), onTap: () => Navigator.pop(c, 'picture')),
        ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        if (canRemove) ListTile(leading: const Icon(Icons.undo), title: const Text('Use the usual picture'), onTap: () => Navigator.pop(c, 'remove')),
      ]),
    ),
  );
  if (source == null) return null;
  if (source == 'remove') return Uint8List(0);
  if (source == 'picture') return context.mounted ? await Navigator.push<Uint8List>(context, MaterialPageRoute(builder: (_) => PictureGallery(name: name))) : null;
  final f = await ImagePicker().pickImage(source: source as ImageSource, maxWidth: 600, maxHeight: 600, imageQuality: 75);
  return f == null ? null : await f.readAsBytes();
}

/// A product photo in a rounded square, or the picture that suits its [name], or a placeholder icon.
class ProductThumb extends StatelessWidget {
  final Uint8List? photo;
  final double size;
  final IconData icon;
  final String name;
  const ProductThumb(this.photo, {super.key, this.name = '', this.size = 44, this.icon = Icons.inventory_2_outlined});
  @override
  Widget build(BuildContext context) {
    final own = photo != null && photo!.isNotEmpty;
    final usual = own ? null : pictureFor(name);
    return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Container(
          width: size,
          height: size,
          color: const Color(0xFFEAF0F5),
          child: own
              ? Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true)
              : (usual == null
                  ? Icon(icon, size: size * 0.5, color: const Color(0xFF8DA2B5))
                  : Padding(padding: EdgeInsets.all(size * 0.13), child: Image.asset(pictureAsset(usual), gaplessPlayback: true))),
        ),
      );
  }
}
