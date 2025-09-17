import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'dart:io';
import 'dart:developer';
import 'package:auth/ocr_screen.dart';
import 'package:auth/database/counter_model.dart';

class ImageCropperScreen extends StatefulWidget {
  final String imagePath;
  final Counter? counter; // Add counter parameter

  const ImageCropperScreen({super.key, required this.imagePath, this.counter});

  @override
  State<ImageCropperScreen> createState() => _ImageCropperScreenState();
}

class _ImageCropperScreenState extends State<ImageCropperScreen> {
  String? croppedImagePath;
  bool isCropping = false;

  @override
  void initState() {
    super.initState();
    // Validate image file exists on init
    _validateImageFile();
  }

  void _validateImageFile() {
    final file = File(widget.imagePath);
    if (!file.existsSync()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image file not found. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
          Navigator.pop(context);
        }
      });
    }
  }

  Future<void> _cropImage() async {
    if (isCropping) return;

    setState(() {
      isCropping = true;
    });

    try {
      log('Starting crop process...');
      log('Image path: ${widget.imagePath}');

      // Double-check if file exists
      final file = File(widget.imagePath);
      if (!file.existsSync()) {
        throw Exception(
          'Image file does not exist at path: ${widget.imagePath}',
        );
      }

      // Check file size (optional - helps debug issues)
      final fileSize = await file.length();
      log('File size: $fileSize bytes');

      if (fileSize == 0) {
        throw Exception('Image file is empty');
      }

      log('File exists and has content, proceeding with crop...');

      final croppedFile = await ImageCropper().cropImage(
        sourcePath: widget.imagePath,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 90,
        maxWidth: 1080,
        maxHeight: 1080,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: widget.counter != null
                ? 'Crop ${widget.counter!.name}'
                : 'Crop Image',
            toolbarColor: Colors.blue,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
            statusBarColor: Colors.blue,
            activeControlsWidgetColor: Colors.blue,
            backgroundColor: Colors.black,
            cropGridColor: Colors.white,
            cropFrameColor: Colors.blue,
            hideBottomControls: false,
            showCropGrid: true,
            cropStyle: CropStyle.rectangle,
            aspectRatioPresets: [
              CropAspectRatioPreset.original,
              CropAspectRatioPreset.square,
              CropAspectRatioPreset.ratio3x2,
              CropAspectRatioPreset.ratio4x3,
              CropAspectRatioPreset.ratio16x9,
            ],
          ),
          IOSUiSettings(
            title: widget.counter != null
                ? 'Crop ${widget.counter!.name}'
                : 'Crop Image',
            doneButtonTitle: 'Done',
            cancelButtonTitle: 'Cancel',
            minimumAspectRatio: 0.1,
            aspectRatioLockEnabled: false,
            resetAspectRatioEnabled: true,
            rotateButtonsHidden: false,
            resetButtonHidden: false,
            aspectRatioPickerButtonHidden: false,
            hidesNavigationBar: false,
            rectX: 0,
            rectY: 0,
            rectWidth: 1,
            rectHeight: 1,
          ),
        ],
      );

      log('Crop operation completed');

      if (mounted) {
        if (croppedFile != null) {
          log('Cropped file path: ${croppedFile.path}');

          // Verify the cropped file exists and has content
          final croppedFileObj = File(croppedFile.path);
          if (croppedFileObj.existsSync()) {
            final croppedFileSize = await croppedFileObj.length();
            log('Cropped file size: $croppedFileSize bytes');

            if (croppedFileSize > 0) {
              setState(() {
                croppedImagePath = croppedFile.path;
              });

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Image cropped successfully!'),
                  backgroundColor: Colors.green,
                ),
              );
            } else {
              throw Exception('Cropped file is empty');
            }
          } else {
            throw Exception('Cropped file was not created properly');
          }
        } else {
          log('Crop was cancelled by user');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cropping was cancelled'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      log('Error cropping image: $e');
      if (mounted) {
        String errorMessage = 'Error cropping image: ';
        if (e.toString().contains('OutOfMemoryError') ||
            e.toString().contains('memory')) {
          errorMessage += 'Image too large. Try using a smaller image.';
        } else if (e.toString().contains('permission')) {
          errorMessage += 'Permission denied. Please check app permissions.';
        } else if (e.toString().contains('not found') ||
            e.toString().contains('exist')) {
          errorMessage += 'Image file not found.';
        } else {
          errorMessage += e.toString();
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _cropImage(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isCropping = false;
        });
      }
    }
  }

  void _navigateToOCR() {
    if (croppedImagePath != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => OCRScreen(
            imagePath: croppedImagePath!,
            counter: widget.counter, // Pass the counter to OCR
          ),
        ),
      );
    }
  }

  void _skipCropAndProceed() {
    // Use original image for OCR
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OCRScreen(
          imagePath: widget.imagePath,
          counter: widget.counter, // Pass the counter to OCR
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.counter != null
              ? 'Crop ${widget.counter!.name}'
              : 'Crop Image',
        ),
        backgroundColor: Colors.blue,
        actions: [
          if (!isCropping)
            IconButton(
              icon: const Icon(Icons.help_outline),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('How to Crop'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.counter != null) ...[
                          Text(
                            'Counter: ${widget.counter!.name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('📊 Focus on the counter digits only'),
                          const SizedBox(height: 8),
                          const Text('✂️ Remove unnecessary background'),
                          const SizedBox(height: 8),
                          const Text(
                            '🎯 Make sure all digits are clearly visible',
                          ),
                          const SizedBox(height: 12),
                        ],
                        const Text(
                          'Tap "Start Cropping" to open the crop tool.\n',
                        ),
                        const Text('In the crop tool:'),
                        const Text('• Drag corners to resize'),
                        const Text('• Drag center to move'),
                        const Text('• Use toolbar options as needed'),
                        const Text('• Tap checkmark when done'),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Got it'),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // Counter info bar
          if (widget.counter != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.speed, color: Colors.blue, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.counter!.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.counter!.value != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Current value: ${widget.counter!.value}',
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ],
              ),
            ),

          // Show image preview
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: croppedImagePath != null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Cropped Image:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: Image.file(
                              File(croppedImagePath!),
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.error, color: Colors.red),
                                      Text('Error loading cropped image'),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Original Image:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: Image.file(
                              File(widget.imagePath),
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.error, color: Colors.red),
                                      Text('Error loading original image'),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),

          // Buttons section
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Debug info (can be removed in production)
                Container(
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Original: ${widget.imagePath}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (croppedImagePath != null)
                        Text(
                          'Cropped: $croppedImagePath',
                          style: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),

                // Action buttons
                if (croppedImagePath == null && !isCropping) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _cropImage,
                      icon: const Icon(Icons.crop),
                      label: const Text('Start Cropping'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _skipCropAndProceed,
                      icon: const Icon(Icons.skip_next),
                      label: const Text('Skip Crop - Use Original'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                ],

                if (isCropping) ...[
                  SizedBox(
                    width: double.infinity,
                    child: Card(
                      color: Colors.orange,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Opening crop tool...',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                                if (widget.counter != null)
                                  Text(
                                    'For: ${widget.counter!.name}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                if (croppedImagePath != null && !isCropping) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _cropImage,
                        icon: const Icon(Icons.crop),
                        label: const Text('Crop Again'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _navigateToOCR,
                        icon: const Icon(Icons.text_fields),
                        label: const Text('Read Value'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Image cropped successfully!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        Navigator.popUntil(context, (route) => route.isFirst);
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Done (Skip Value Reading)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: isCropping ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
