import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'settings_text.dart';

const maxAvatarBytes = 20 * 1024 * 1024;

Uint8List avatarJpeg(Uint8List bytes) {
  if (bytes.length > maxAvatarBytes) throw const FormatException();
  final decoder = img.findDecoderForData(bytes);
  if (decoder is! img.JpegDecoder && decoder is! img.PngDecoder)
    throw const FormatException();
  final info = decoder!.startDecode(bytes);
  if (info == null || info.width * info.height > 20000000)
    throw const FormatException();
  final photo = decoder.decodeFrame(0);
  if (photo == null) throw const FormatException();
  final square = img.copyResizeCropSquare(
    img.bakeOrientation(photo),
    size: 256,
    interpolation: img.Interpolation.linear,
  );
  final clean = img.Image(width: 256, height: 256);
  img.fill(clean, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(clean, square);
  return img.encodeJpg(clean, quality: 86);
}

class AvatarInput extends StatelessWidget {
  final SettingsText t;
  final Uint8List? image;
  final ValueChanged<Uint8List?> onChanged;
  const AvatarInput({
    super.key,
    required this.t,
    required this.image,
    required this.onChanged,
  });
  Future<void> pick(BuildContext context) async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (file == null) return;
      if (await file.length() > maxAvatarBytes) throw const FormatException();
      final bytes = avatarJpeg(await file.readAsBytes());
      if (context.mounted) onChanged(bytes);
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Chọn ảnh JPG hoặc PNG tối đa 20 MB · 20 MP'))),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CircleAvatar(
        radius: 44,
        backgroundImage: image == null ? null : MemoryImage(image!),
        child: image == null
            ? const Icon(Icons.person_outline, size: 42)
            : null,
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: () => pick(context),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(t('Tải ảnh lên')),
          ),
          if (image != null)
            TextButton(
              onPressed: () => onChanged(null),
              child: Text(t('Xoá ảnh')),
            ),
        ],
      ),
      Text(
        t('Chọn ảnh JPG hoặc PNG tối đa 20 MB · 20 MP'),
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ),
      const SizedBox(height: 20),
    ],
  );
}
