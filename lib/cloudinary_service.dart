import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'app_config.dart';

class CloudinaryUploadResult {
  final String? url;
  final String? info;
  final String? error;
  CloudinaryUploadResult({this.url, this.info, this.error});
}

class CloudinaryService {
  static final ImagePicker _picker = ImagePicker();

  static bool _isConfigMissing() {
    return AppConfig.cloudinaryCloudName.contains('ISI_CLOUD_NAME') ||
        AppConfig.cloudinaryUploadPreset.contains('ISI_UPLOAD_PRESET');
  }

  static String _optimizeUrl(String rawUrl, {required bool isVideo}) {
    if (!rawUrl.contains('/upload/')) return rawUrl;
    final tr = isVideo ? '/upload/f_mp4,q_auto:eco,vc_auto,w_720/' : '/upload/f_auto,q_auto:good,w_1080/';
    return rawUrl.replaceFirst('/upload/', tr);
  }

  // Upload foto umum (Profil, Servis HP, Produk Store)
  static Future<CloudinaryUploadResult?> pickAndUpload(
    BuildContext context, {
    String folder = '2s_member',
  }) async {
    if (_isConfigMissing()) {
      return CloudinaryUploadResult(error: 'Isi cloudinaryCloudName & cloudinaryUploadPreset di lib/app_config.dart dulu.');
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(leading: const Icon(Icons.camera_alt), title: const Text('Ambil Foto dari Kamera'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library), title: const Text('Pilih Foto dari Galeri'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (source == null) return null;

    final XFile? file = await _picker.pickImage(source: source, maxWidth: 1200, imageQuality: 78);
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    return _uploadBytes(bytes, file.name, folder: folder, isVideo: false);
  }

  // UPLOAD FOTO HEADER PROMO BERANDA ALA DANA
  // SYARAT KETAT: Landscape, Rasio 1.40 - 1.95 (3:2 / 16:10 / 16:9), Min 800x450, Maks 1920x1280, Maks 500 KB
  static Future<CloudinaryUploadResult?> pickAndUploadHomeHeaderImage() async {
    if (_isConfigMissing()) {
      return CloudinaryUploadResult(error: 'Konfigurasi Cloudinary belum diisi.');
    }
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1200,
      imageQuality: 82,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final kb = (bytes.lengthInBytes / 1024).round();
    if (bytes.lengthInBytes > 500 * 1024) {
      return CloudinaryUploadResult(error: 'Ukuran file terlalu besar ($kb KB). Maksimal 500 KB agar Beranda tetap ringan & cepat dimuat.');
    }

    final ui.Image img = await decodeImageFromList(bytes);
    final w = img.width;
    final h = img.height;
    img.dispose();

    if (w <= h) {
      return CloudinaryUploadResult(
        error: 'Foto Header Beranda wajib Landscape/Mendatar (${w}x$h px ditolak). Gunakan gambar mendatar rasio 16:10 atau 16:9 (misal 1200x750 atau 1280x720 px).',
      );
    }
    if (w < 800 || h < 450) {
      return CloudinaryUploadResult(
        error: 'Resolusi terlalu kecil (${w}x$h px). Minimal 800x450 px agar promo terlihat tajam dan tidak pecah.',
      );
    }
    if (w > 1920 || h > 1280) {
      return CloudinaryUploadResult(
        error: 'Resolusi terlalu besar (${w}x$h px). Maksimal 1920x1280 px.',
      );
    }

    final ratio = w / h;
    if (ratio < 1.40 || ratio > 1.95) {
      return CloudinaryUploadResult(
        error: 'Rasio gambar (${ratio.toStringAsFixed(2)}:1 / ${w}x$h px) tidak sesuai area header! Wajib rasio 1.40–1.95 (sekitar 3:2, 16:10, atau 16:9, contoh 1200x750 atau 1280x720 px) agar tidak terpotong aneh.',
      );
    }

    final res = await _uploadBytes(bytes, file.name, folder: '2s_member/home_header', isVideo: false);
    if (res.url != null) {
      return CloudinaryUploadResult(
        url: res.url,
        info: 'Lolos: ${w}x$h px (Rasio ${ratio.toStringAsFixed(2)}:1) • $kb KB',
      );
    }
    return res;
  }

  // UPLOAD FOTO SPLASH SCREEN (SYARAT KETAT: Portrait, 540x960 - 1080x1920, Maks 400 KB)
  static Future<CloudinaryUploadResult?> pickAndUploadSplashImage() async {
    if (_isConfigMissing()) {
      return CloudinaryUploadResult(error: 'Konfigurasi Cloudinary belum diisi.');
    }
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      maxHeight: 1920,
      imageQuality: 78,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final kb = (bytes.lengthInBytes / 1024).round();
    if (bytes.lengthInBytes > 400 * 1024) {
      return CloudinaryUploadResult(error: 'Ukuran foto terlalu besar ($kb KB). Maksimal 400 KB agar ringan dibuka user.');
    }

    final ui.Image img = await decodeImageFromList(bytes);
    final w = img.width;
    final h = img.height;
    img.dispose();

    if (h <= w) {
      return CloudinaryUploadResult(error: 'Foto Splash wajib Portrait/Tegak (${w}x$h px ditolak). Gunakan rasio 9:16.');
    }
    if (w < 540 || h < 960) {
      return CloudinaryUploadResult(error: 'Resolusi terlalu kecil (${w}x$h px). Minimal 540x960 px agar tidak pecah.');
    }
    if (w > 1080 || h > 1920) {
      return CloudinaryUploadResult(error: 'Resolusi terlalu besar (${w}x$h px). Maksimal 1080x1920 px.');
    }
    final ratio = h / w;
    if (ratio < 1.3 || ratio > 2.35) {
      return CloudinaryUploadResult(error: 'Rasio foto kurang pas (${w}x$h px). Gunakan ukuran layar HP (sekitar 9:16).');
    }

    final res = await _uploadBytes(bytes, file.name, folder: '2s_member/splash', isVideo: false);
    if (res.url != null) {
      return CloudinaryUploadResult(url: res.url, info: 'Lolos: ${w}x$h px • $kb KB');
    }
    return res;
  }

  // UPLOAD VIDEO SPLASH SCREEN (SYARAT KETAT: MP4, Portrait, Maks 6 Detik, Maks 3 MB)
  static Future<CloudinaryUploadResult?> pickAndUploadSplashVideo() async {
    if (_isConfigMissing()) {
      return CloudinaryUploadResult(error: 'Konfigurasi Cloudinary belum diisi.');
    }
    final XFile? file = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 6),
    );
    if (file == null) return null;

    final ioFile = File(file.path);
    final fileSize = await ioFile.length();
    final mb = (fileSize / (1024 * 1024)).toStringAsFixed(2);
    if (fileSize > 3 * 1024 * 1024) {
      return CloudinaryUploadResult(error: 'Ukuran video terlalu besar ($mb MB). Maksimal 3 MB agar cepat dibuka.');
    }

    final vc = VideoPlayerController.file(ioFile);
    try {
      await vc.initialize();
      final dur = vc.value.duration;
      final size = vc.value.size;
      if (dur.inMilliseconds > 6500) {
        return CloudinaryUploadResult(error: 'Durasi video ${dur.inSeconds} detik terlalu panjang. Maksimal 6 detik.');
      }
      if (size.height < size.width) {
        return CloudinaryUploadResult(error: 'Video wajib Portrait/Tegak (${size.width.toInt()}x${size.height.toInt()} ditolak).');
      }
      if (size.width > 1080 || size.height > 1920) {
        return CloudinaryUploadResult(error: 'Resolusi video terlalu besar (${size.width.toInt()}x${size.height.toInt()}). Maksimal 1080x1920.');
      }

      final bytes = await file.readAsBytes();
      final res = await _uploadBytes(bytes, file.name, folder: '2s_member/splash', isVideo: true);
      if (res.url != null) {
        return CloudinaryUploadResult(
          url: res.url,
          info: 'Lolos: ${size.width.toInt()}x${size.height.toInt()} • ${dur.inSeconds}s • $mb MB',
        );
      }
      return res;
    } catch (e) {
      return CloudinaryUploadResult(error: 'Gagal membaca video: $e');
    } finally {
      await vc.dispose();
    }
  }

  static Future<CloudinaryUploadResult> _uploadBytes(
    List<int> bytes,
    String fileName, {
    required String folder,
    required bool isVideo,
  }) async {
    try {
      final resource = isVideo ? 'video' : 'image';
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/${AppConfig.cloudinaryCloudName}/$resource/upload');
      final req = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = AppConfig.cloudinaryUploadPreset
        ..fields['folder'] = folder
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));

      final streamed = await req.send();
      final resp = await http.Response.fromStream(streamed);
      final data = jsonDecode(resp.body) as Map<String, dynamic>;

      if (resp.statusCode >= 200 && resp.statusCode < 300 && data['secure_url'] != null) {
        final optUrl = _optimizeUrl(data['secure_url'].toString(), isVideo: isVideo);
        return CloudinaryUploadResult(url: optUrl);
      }
      final errMsg = data['error']?['message'] ?? 'Upload gagal (${resp.statusCode})';
      return CloudinaryUploadResult(error: errMsg.toString());
    } catch (e) {
      return CloudinaryUploadResult(error: 'Error upload Cloudinary: $e');
    }
  }
}
// AKHIR FILE cloudinary_service.dart
