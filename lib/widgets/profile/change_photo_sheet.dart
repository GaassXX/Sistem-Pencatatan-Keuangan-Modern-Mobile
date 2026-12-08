import 'package:flutter/material.dart';

class ChangePhotoSheet extends StatelessWidget {
  static const double avatarMaxWidth = 512;
  static const double avatarMaxHeight = 512;
  static const int avatarImageQuality = 75;

  final bool hasAvatar;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onDeleteAvatar;

  const ChangePhotoSheet({
    super.key,
    required this.hasAvatar,
    required this.primaryText,
    required this.secondaryText,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onDeleteAvatar,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 45,
                height: 5,
                decoration: BoxDecoration(
                  color: secondaryText.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Foto Profil',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              onTap: onPickCamera,
              leading: Icon(Icons.camera_alt_outlined, color: primaryText),
              title: Text(
                'Ambil Foto',
                style: TextStyle(
                  color: primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            ListTile(
              onTap: onPickGallery,
              leading: Icon(Icons.photo_library_outlined, color: primaryText),
              title: Text(
                'Pilih dari Galeri',
                style: TextStyle(
                  color: primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            if (hasAvatar) ...[
              const Divider(height: 16),
              ListTile(
                onTap: onDeleteAvatar,
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red,
                ),
                title: const Text(
                  'Hapus Foto Profil',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
