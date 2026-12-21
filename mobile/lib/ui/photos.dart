import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Takes a photo with the camera or picks one from the gallery, made small enough
/// to keep the phone's database light (about 600 pixels, JPEG).
Future<Uint8List?> pickPhoto(BuildContext context, {bool canRemove = false}) async {
  final source = await showModalBottomSheet<Object>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        if (canRemove) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Remove photo'), onTap: () => Navigator.pop(c, 'remove')),
      ]),
    ),
  );
  if (source == null) return null;
  if (source == 'remove') return Uint8List(0);
  final f = await ImagePicker().pickImage(source: source as ImageSource, maxWidth: 600, maxHeight: 600, imageQuality: 75);
  return f == null ? null : await f.readAsBytes();
}

/// A product photo in a rounded square, or a placeholder icon.
class ProductThumb extends StatelessWidget {
  final Uint8List? photo;
  final double size;
  final IconData icon;
  const ProductThumb(this.photo, {super.key, this.size = 44, this.icon = Icons.inventory_2_outlined});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Container(
          width: size,
          height: size,
          color: const Color(0xFFEAF0F5),
          child: photo == null || photo!.isEmpty
              ? Icon(icon, size: size * 0.5, color: const Color(0xFF8DA2B5))
              : Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      );
}
