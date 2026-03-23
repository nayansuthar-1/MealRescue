import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class StorageService {
  /// **Base64 Alternative:** Storing images as Base64 strings in Firestore.
  /// This bypasses the need for a Firebase Storage bucket and is 100% free.
  /// Max Firestore doc size is 1MB, so we compress heavily.

  /// Process food image: Compress and return Base64 string.
  Future<String> uploadDonationFoodImage(String donationId, File imageFile) async {
    return _processToBase64(imageFile);
  }

  /// Process proof image: Compress and return Base64 string.
  Future<String> uploadDonationProofImage(String donationId, File imageFile) async {
    return _processToBase64(imageFile);
  }

  /// Process profile photo: Compress and return Base64 string.
  Future<String> uploadProfilePhoto(String userId, File imageFile) async {
    return _processToBase64(imageFile);
  }

  /// Compresses the image and converts it to a Base64 Data URI.
  Future<String> _processToBase64(File file) async {
    // 1. Compress image to a smaller size for Base64 (max 800px)
    final compressedFile = await _compressImage(file);
    
    // 2. Read as bytes
    final bytes = await compressedFile.readAsBytes();
    
    // 3. Convert to Base64
    final base64String = base64Encode(bytes);
    debugPrint('Base64 image size: ${base64String.length} bytes');
    
    // 4. Return Data URI
    return 'data:image/jpeg;base64,$base64String';
  }

  /// Utility: Compress JPEG/PNG to high compression for Base64 storage.
  Future<File> _compressImage(File file) async {
    final tempDir = await getTemporaryDirectory();
    final path = p.join(tempDir.path, 'tx_${DateTime.now().millisecondsSinceEpoch}.jpg');

    // More aggressive compression for Base64
    final result = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      path,
      quality: 35, // Aggressive compression for Base64 storage
      minWidth: 600, // Reduced resolution
      minHeight: 600,
    );

    if (result == null) return file;
    return File(result.path);
  }
}
