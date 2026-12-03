import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Picking a photo (for a parent note).
///
/// The real one opens the system photo picker: Android's photo picker, the
/// iPhone's library, or the browser's file chooser. The app never gets access
/// to the whole gallery, only to the one photo the grown-up picks.
abstract interface class PhotoPicker {
  /// A local path (or a `blob:` URL in a browser), or null if cancelled.
  Future<String?> pick();
}

class DevicePhotoPicker implements PhotoPicker {
  final _picker = ImagePicker();

  @override
  Future<String?> pick() async {
    try {
      // Shrunk on the device before upload: smaller, faster, and well under
      // the 5 MB limit in storage.rules.
      final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      return file?.path;
    } on Object {
      return null; // permission refused or no picker available
    }
  }
}

class FakePhotoPicker implements PhotoPicker {
  String? next = 'fake-photo.jpg';
  @override
  Future<String?> pick() async => next;
}

/// Shows a note photo from wherever it is: the server (https), a browser
/// (blob:), or a file on this phone (offline mode, or before the upload finishes).
class NotePhoto extends StatelessWidget {
  const NotePhoto(this.src, {super.key, this.height = 180});

  final String src;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget broken(BuildContext _, Object _, StackTrace? _) => SizedBox(
      height: height,
      child: const Center(child: Icon(Icons.image_rounded, size: 48, color: Colors.black26)),
    );
    final remote = src.startsWith('http') || src.startsWith('blob:');
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: remote
          ? Image.network(src, height: height, width: double.infinity, fit: BoxFit.cover, errorBuilder: broken)
          : Image.file(File(src), height: height, width: double.infinity, fit: BoxFit.cover, errorBuilder: broken),
    );
  }
}
