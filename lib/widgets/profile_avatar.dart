import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/utils/strings.dart';

/// Foto profil monokrom: inisial (default), 8 maskot clay hasil
/// generate image AI, atau foto pribadi dari galeri yang disalin ke
/// penyimpanan lokal app (tidak diunggah ke server). Pilihan persisten
/// di SharedPreferences kunci [profileAvatarPrefsKey]:
/// `initial` | `maskot:<nama>` | `photo:<path file lokal>`.
const String profileAvatarPrefsKey = 'profile_avatar_choice';

const List<String> profileAvatarMascots = [
  'kucing',
  'burung_hantu',
  'robot',
  'panda',
  'rubah',
  'astronot',
  'beruang',
  'katak',
];

String profileMascotAsset(String name) =>
    'assets/illustrations/clay_maskot_$name.png';

/// Pilihan avatar aktif; dibaca Profil + header Beranda agar keduanya
/// selalu sama tanpa reload layar.
final ValueNotifier<String> profileAvatarChoice = ValueNotifier<String>(
  'initial',
);

bool _avatarLoaded = false;

/// Muat pilihan tersimpan sekali per proses (lazy, tanpa menunda
/// frame pertama Beranda). Gagal baca prefs = tetap inisial.
Future<void> ensureProfileAvatarLoaded() async {
  if (_avatarLoaded) return;
  _avatarLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final v = p.getString(profileAvatarPrefsKey);
    if (v != null && v.isNotEmpty) profileAvatarChoice.value = v;
  } catch (_) {
    // best-effort: avatar inisial tetap tampil.
    debugPrint('profile avatar load failed');
  }
}

Future<void> setProfileAvatarChoice(String value) async {
  profileAvatarChoice.value = value;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString(profileAvatarPrefsKey, value);
  } catch (_) {
    // best-effort: pilihan tetap berlaku sesi ini.
    debugPrint('profile avatar save failed');
  }
}

/// Avatar lingkaran monokrom. Maskot/foto tampil crop lingkaran di
/// atas putih; inisial hitam-putih mengikuti mode.
class ProfileAvatar extends StatefulWidget {
  final double size;
  final String initial;
  final bool showBadge;

  const ProfileAvatar({
    super.key,
    required this.size,
    required this.initial,
    this.showBadge = false,
  });

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  @override
  void initState() {
    super.initState();
    ensureProfileAvatarLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = widget.size;
    return ValueListenableBuilder<String>(
      valueListenable: profileAvatarChoice,
      builder: (context, choice, _) {
        Widget inner;
        if (choice.startsWith('maskot:')) {
          final name = choice.substring(7);
          inner = Image.asset(
            profileMascotAsset(name),
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => _initialFace(dark),
          );
        } else if (choice.startsWith('photo:')) {
          inner = Image.file(
            File(choice.substring(6)),
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => _initialFace(dark),
          );
        } else {
          inner = _initialFace(dark);
        }
        final circle = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: dark ? const Color(0xFF383838) : const Color(0xFFDADADA),
            ),
          ),
          child: ClipOval(child: inner),
        );
        if (!widget.showBadge) return circle;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: dark ? Colors.white : Colors.black,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: dark ? Colors.black : Colors.white,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.edit,
                  size: 10,
                  color: dark ? Colors.black : Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _initialFace(bool dark) {
    return Container(
      color: dark ? Colors.white : Colors.black,
      alignment: Alignment.center,
      child: Text(
        widget.initial,
        style: TextStyle(
          color: dark ? Colors.black : Colors.white,
          fontSize: widget.size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Sheet pilihan foto profil: grid 8 maskot clay, unggah foto
/// pribadi dari galeri (salinan lokal app), atau balik inisial.
Future<void> showProfileAvatarSheet(BuildContext context) async {
  await ensureProfileAvatarLoaded();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final dark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final ink = dark ? Colors.white : Colors.black;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('pf_avatar_title'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<String>(
                valueListenable: profileAvatarChoice,
                builder: (context, choice, _) {
                  return GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    children: [
                      for (final name in profileAvatarMascots)
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () async {
                            await setProfileAvatarChoice('maskot:$name');
                            if (sheetCtx.mounted) {
                              Navigator.pop(sheetCtx);
                            }
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: choice == 'maskot:$name'
                                    ? ink
                                    : (dark
                                          ? const Color(0xFF383838)
                                          : const Color(0xFFDADADA)),
                                width: choice == 'maskot:$name' ? 2.5 : 1,
                              ),
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                profileMascotAsset(name),
                                fit: BoxFit.cover,
                                cacheWidth: 192,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor: dark ? Colors.black : Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(tr('pf_avatar_upload')),
                onPressed: () => _pickPersonalPhoto(sheetCtx),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(
                    color: dark
                        ? const Color(0xFF484848)
                        : const Color(0xFFC6C6C6),
                  ),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () async {
                  await setProfileAvatarChoice('initial');
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                },
                child: Text(tr('pf_avatar_initial')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Ambil foto galeri, salin ke folder dokumen app (lokal saja),
/// simpan path-nya sebagai pilihan. Izin ditolak / galeri gagal
/// dibuka = pesan sopan, pilihan lama tidak berubah.
Future<void> _pickPersonalPhoto(BuildContext sheetCtx) async {
  XFile? picked;
  try {
    picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
  } on PlatformException {
    if (sheetCtx.mounted) {
      ScaffoldMessenger.of(sheetCtx)
          .showSnackBar(SnackBar(content: Text(tr('pf_avatar_denied'))));
    }
    return;
  }
  if (picked == null) return;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/profile_avatar_$stamp.jpg');
    await File(picked.path).copy(dest.path);
    final old = profileAvatarChoice.value;
    await setProfileAvatarChoice('photo:${dest.path}');
    if (old.startsWith('photo:')) {
      try {
        await File(old.substring(6)).delete();
      } catch (_) {
        // best-effort: file foto lama boleh tertinggal.
        debugPrint('profile avatar old photo delete failed');
      }
    }
    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
  } catch (_) {
    if (sheetCtx.mounted) {
      ScaffoldMessenger.of(sheetCtx)
          .showSnackBar(SnackBar(content: Text(tr('pf_avatar_denied'))));
    }
  }
}
