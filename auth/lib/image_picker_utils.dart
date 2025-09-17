import 'dart:developer';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class ImagePickerUtils {
  static final ImagePicker _picker = ImagePicker();

  /// Pick image from gallery with proper error handling
  static Future<String?> pickFromGallery({
    int imageQuality = 100,
    double? maxWidth,
    double? maxHeight,
  }) async {
    try {
      // Check storage permission for Android
      if (Platform.isAndroid) {
        final storageStatus = await Permission.storage.status;
        if (storageStatus.isDenied) {
          final result = await Permission.storage.request();
          if (result != PermissionStatus.granted) {
            log('Storage permission denied');
            return null;
          }
        }
      }

      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: imageQuality,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      );

      if (pickedFile != null) {
        log('Image picked from gallery: ${pickedFile.path}');
        return pickedFile.path;
      } else {
        log('No image selected from gallery');
        return null;
      }
    } catch (e) {
      log('Error picking image from gallery: $e');
      return null;
    }
  }

  /// Pick image from camera with proper error handling
  static Future<String?> pickFromCamera({
    int imageQuality = 100,
    double? maxWidth,
    double? maxHeight,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    try {
      // Check camera permission
      final cameraStatus = await Permission.camera.status;
      if (cameraStatus.isDenied) {
        final result = await Permission.camera.request();
        if (result != PermissionStatus.granted) {
          log('Camera permission denied');
          return null;
        }
      }

      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: imageQuality,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        preferredCameraDevice: preferredCameraDevice,
      );

      if (pickedFile != null) {
        log('Image captured from camera: ${pickedFile.path}');
        return pickedFile.path;
      } else {
        log('No image captured from camera');
        return null;
      }
    } catch (e) {
      log('Error capturing image from camera: $e');
      return null;
    }
  }

  /// Show bottom sheet to choose image source
  static Future<String?> showImageSourceBottomSheet(
    BuildContext context,
  ) async {
    return await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            child: Wrap(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Select Image Source',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildSourceOption(
                            context: context,
                            icon: Icons.camera_alt,
                            label: 'Camera',
                            color: Colors.blue,
                            onTap: () async {
                              Navigator.pop(context);
                              final imagePath = await pickFromCamera();
                              Navigator.pop(context, imagePath);
                            },
                          ),
                          _buildSourceOption(
                            context: context,
                            icon: Icons.photo_library,
                            label: 'Gallery',
                            color: Colors.green,
                            onTap: () async {
                              Navigator.pop(context);
                              final imagePath = await pickFromGallery();
                              Navigator.pop(context, imagePath);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _buildSourceOption({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Show error snackbar
  static void showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Dismiss',
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }

  /// Validate if file exists and is a valid image
  static bool isValidImageFile(String? path) {
    if (path == null || path.isEmpty) return false;

    final file = File(path);
    if (!file.existsSync()) return false;

    final extension = path.toLowerCase();
    return extension.endsWith('.jpg') ||
        extension.endsWith('.jpeg') ||
        extension.endsWith('.png') ||
        extension.endsWith('.gif') ||
        extension.endsWith('.webp');
  }
}
