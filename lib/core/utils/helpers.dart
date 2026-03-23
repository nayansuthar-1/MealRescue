/// Utility helpers used across the app.
///
/// Keep pure functions here — no Flutter/widget imports.
/// This makes the helpers easy to unit-test.
library;

import 'dart:io';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart'; // Still used for Map links
import 'package:flutter/services.dart';

class Helpers {
  Helpers._();

  static const _platform = MethodChannel('com.mealrescue/intent');

  /// Formats a [DateTime] into a human-readable string.
  /// Example: "Mar 01, 2026 – 11:30 PM"
  static String formatDateTime(DateTime dateTime) {
    return DateFormat('MMM dd, yyyy – hh:mm a').format(dateTime);
  }

  /// Returns a friendly label for a donation status.
  static String statusLabel(String status) {
    switch (status) {
      case 'open':
        return 'Open';
      case 'accepted':
        return 'Accepted';
      case 'delivered':
        return 'Delivered';
      case 'received':
        return 'Received by NGO';
      case 'pending_approval':
        return 'Pending Approval';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  /// Mock distance calculation between two locations (simple string matching).
  ///
  /// In a real app this would use GPS coordinates (lat/lng).
  /// For the MVP we return a random-ish distance based on hash codes.
  static double mockDistance(String locationA, String locationB) {
    final diff = (locationA.hashCode - locationB.hashCode).abs();
    // Produce a value between 0.5 km and 15 km
    return (diff % 145 + 5) / 10.0;
  }

  /// Opens an external map application at the given location or coordinates.
  static Future<void> openMap(
    String address, [
    double? lat,
    double? lng,
  ]) async {
    Uri uri;
    if (lat != null && lng != null) {
      uri = Uri.parse(
        "https://www.google.com/maps/search/?api=1&query=$lat,$lng",
      );
    } else {
      final formattedAddress = Uri.encodeComponent(address);
      uri = Uri.parse(
        "https://www.google.com/maps/search/?api=1&query=$formattedAddress",
      );
    }

    try {
      if (await canLaunchUrl(uri)) {
        // Use externalApplication mode for consistent behavior
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback for some environments
        await launchUrl(uri);
      }
    } catch (e) {
      print('Map launch error: $e');
    }
  }

  /// Downloads an image to a temporary file and opens the native Share/Save sheet.
  /// This bypasses all URL launcher and permission restrictions by handling
  /// the file bytes directly in memory and letting the OS share sheet do the rest.
  static Future<String?> downloadImage(String url, {String? shareText}) async {
    try {
      // 1. Get Temporary Directory
      final tempDir = await getTemporaryDirectory();
      final fileName =
          'meal_rescue_img_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savePath = '${tempDir.path}/$fileName';

      // 2. Decode Base64 or Download Network Bytes
      if (url.startsWith('data:image')) {
        final parts = url.split(',');
        if (parts.length == 2) {
          final bytes = base64Decode(parts[1]);
          final file = File(savePath);
          await file.writeAsBytes(bytes);
        } else {
          return 'Invalid image data format.';
        }
      } else {
        if (!url.startsWith('http://') && !url.startsWith('https://')) {
          url = 'https://$url';
        }
        await Dio()
            .download(
              url,
              savePath,
              options: Options(receiveTimeout: const Duration(seconds: 15)),
            )
            .timeout(const Duration(seconds: 20));
      }

      // 3. Trigger native Share/Save sheet
      final result = await Share.shareXFiles([
        XFile(savePath),
      ], text: shareText ?? 'Meal Rescue Image');

      if (result.status == ShareResultStatus.success) {
        return null; // Successfully shared/saved
      } else if (result.status == ShareResultStatus.dismissed) {
        return 'Action cancelled.';
      }
      return null;
    } on DioException catch (e) {
      print('Dio network error: ${e.message} - ${e.error}');
      return 'Download failed: ${e.error ?? e.message ?? "Unknown network error"}';
    } catch (e) {
      print('Could not prepare image for sharing: $e');
      return 'Error: $e';
    }
  }
}
