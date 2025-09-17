import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:developer';
import 'package:auth/final_image_screen.dart';
import 'package:auth/database/counter_model.dart';

class OCRScreen extends StatefulWidget {
  final String imagePath;
  final Counter? counter;
  const OCRScreen({super.key, required this.imagePath, this.counter});

  @override
  State<OCRScreen> createState() => _OCRScreenState();
}

class _OCRScreenState extends State<OCRScreen> {
  String extractedText = '';
  String filteredNumbers = '';
  bool isLoading = false;
  bool hasError = false;
  late TextRecognizer textRecognizer;

  @override
  void initState() {
    super.initState();
    textRecognizer = TextRecognizer();
    // Validate image file exists on init
    _validateImageFile();
    _extractText();
  }

  @override
  void dispose() {
    textRecognizer.close();
    super.dispose();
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

  Future<void> _extractText() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
      extractedText = '';
      filteredNumbers = '';
    });

    try {
      log('Starting OCR process...');
      log('Image path: ${widget.imagePath}');

      // Double-check if file exists
      final file = File(widget.imagePath);
      if (!file.existsSync()) {
        throw Exception(
          'Image file does not exist at path: ${widget.imagePath}',
        );
      }

      // Check file size
      final fileSize = await file.length();
      log('File size: $fileSize bytes');

      if (fileSize == 0) {
        throw Exception('Image file is empty');
      }

      log('File exists and has content, proceeding with OCR...');

      final inputImage = InputImage.fromFilePath(widget.imagePath);
      final RecognizedText recognizedText = await textRecognizer.processImage(
        inputImage,
      );

      if (mounted) {
        final allText = recognizedText.text;
        final numbers = _extractNumbers(allText);

        setState(() {
          extractedText = allText;
          filteredNumbers = numbers;
          isLoading = false;
        });

        log('OCR completed successfully');
        log('Extracted text: $allText');
        log('Filtered numbers: $numbers');

        if (allText.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.counter != null
                    ? 'Text extracted for ${widget.counter!.name}!'
                    : 'Text extracted successfully!',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      log('Error during OCR: $e');
      if (mounted) {
        String errorMessage = 'Error extracting text: ';
        if (e.toString().contains('OutOfMemoryError') ||
            e.toString().contains('memory')) {
          errorMessage += 'Image too large. Try using a smaller image.';
        } else if (e.toString().contains('permission')) {
          errorMessage += 'Permission denied. Please check app permissions.';
        } else if (e.toString().contains('not found') ||
            e.toString().contains('exist')) {
          errorMessage += 'Image file not found.';
        } else if (e.toString().contains('ML Kit')) {
          errorMessage += 'ML Kit service unavailable. Please try again.';
        } else {
          errorMessage += e.toString();
        }

        setState(() {
          hasError = true;
          isLoading = false;
          extractedText = errorMessage;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('OCR failed. Please try again.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _extractText(),
            ),
          ),
        );
      }
    }
  }

  String _extractNumbers(String text) {
    // Extract ALL digits from the text, ignoring spaces and other characters
    final RegExp digitRegex = RegExp(r'\d');
    final matches = digitRegex.allMatches(text);

    // Concatenate all digits found into one continuous string
    String result = matches.map((match) => match.group(0)!).join('');

    log('OCR _extractNumbers: Input="$text", Output="$result"');
    return result;
  }

  Future<void> _copyToClipboard(String textToCopy) async {
    if (textToCopy.isNotEmpty && !hasError) {
      await Clipboard.setData(ClipboardData(text: textToCopy));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Text copied to clipboard!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  void _navigateToFinalScreen() {
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FinalImageScreen(
            imagePath: widget.imagePath,
            extractedText: extractedText,
            counter: widget.counter, // Pass the counter to final screen
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.counter != null
              ? 'Read ${widget.counter!.name}'
              : 'Text Recognition',
        ),
        backgroundColor: Colors.purple,
        actions: [
          if (!isLoading)
            IconButton(
              icon: const Icon(Icons.help_outline),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Text Recognition'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.counter != null) ...[
                          Text(
                            'Counter: ${widget.counter!.name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('🔍 Reading counter value from image'),
                          const SizedBox(height: 8),
                          const Text('📊 Numbers will be highlighted'),
                          const SizedBox(height: 8),
                          const Text('✏️ You can copy or edit the results'),
                          const SizedBox(height: 12),
                        ],
                        const Text('The app will:'),
                        const Text('• Extract all text from the image'),
                        const Text('• Highlight numbers found'),
                        const Text('• Allow you to copy results'),
                        const Text('• Let you proceed to save the data'),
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
          if (!isLoading)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _extractText,
              tooltip: 'Extract text again',
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Counter info bar
              if (widget.counter != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.purple.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.speed,
                            color: Colors.purple,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.counter!.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.purple,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (widget.counter!.value != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Current value: ${widget.counter!.value}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              // Image preview section
              Container(
                height: 180, // Reduced from 200
                width: double.infinity,
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(widget.imagePath),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error, color: Colors.red),
                            Text('Error loading image'),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Text extraction section - Fixed height instead of Expanded
              Container(
                height: 300, // Fixed height
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade50,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isLoading) ...[
                      Expanded(
                        child: Center(
                          child: Card(
                            color: Colors.purple,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 16),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Reading text from image...',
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
                      ),
                    ] else ...[
                      // Show extracted numbers first if available
                      if (filteredNumbers.isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.filter_9_plus,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Numbers Found:',
                              style: TextStyle(
                                fontSize: 16, // Reduced from 18
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(
                                Icons.copy,
                                size: 18,
                              ), // Reduced size
                              onPressed: () =>
                                  _copyToClipboard(filteredNumbers),
                              tooltip: 'Copy numbers',
                            ),
                          ],
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8), // Reduced padding
                          margin: const EdgeInsets.only(
                            bottom: 12,
                          ), // Reduced margin
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: SelectableText(
                            filteredNumbers,
                            style: const TextStyle(
                              fontSize: 16, // Reduced from 18
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                      ],

                      // Show all extracted text
                      Row(
                        children: [
                          Icon(
                            hasError ? Icons.error : Icons.text_fields,
                            color: hasError ? Colors.red : Colors.purple,
                            size: 18, // Reduced size
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hasError ? 'Error occurred' : 'All Extracted Text:',
                            style: TextStyle(
                              fontSize: 16, // Reduced from 18
                              fontWeight: FontWeight.bold,
                              color: hasError ? Colors.red : Colors.purple,
                            ),
                          ),
                          if (!hasError && extractedText.isNotEmpty) ...[
                            const Spacer(),
                            IconButton(
                              icon: const Icon(
                                Icons.copy,
                                size: 18,
                              ), // Reduced size
                              onPressed: () => _copyToClipboard(extractedText),
                              tooltip: 'Copy all text',
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8), // Reduced height

                      Expanded(
                        child: SingleChildScrollView(
                          child: extractedText.isEmpty && !hasError
                              ? const Center(
                                  child: Text(
                                    'No text found in the image.',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                )
                              : SelectableText(
                                  extractedText,
                                  style: TextStyle(
                                    fontSize: 14, // Reduced from 16
                                    color: hasError
                                        ? Colors.red
                                        : Colors.black87,
                                    height: 1.4, // Reduced line height
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Action buttons
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // Main action buttons
                    if (!isLoading &&
                        extractedText.isNotEmpty &&
                        !hasError) ...[
                      if (filteredNumbers.isNotEmpty) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _copyToClipboard(filteredNumbers),
                            icon: const Icon(Icons.filter_9_plus),
                            label: const Text('Copy Numbers Only'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ), // Reduced padding
                              textStyle: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8), // Reduced height
                      ],

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _copyToClipboard(extractedText),
                              icon: const Icon(Icons.copy),
                              label: const Text('Copy All'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ), // Reduced padding
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _navigateToFinalScreen,
                              icon: const Icon(Icons.check),
                              label: const Text('Done'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ), // Reduced padding
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8), // Reduced height
                    ],

                    // Navigation buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isLoading
                                ? null
                                : () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Back to Crop'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ), // Reduced padding
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isLoading
                                ? null
                                : () {
                                    Navigator.popUntil(
                                      context,
                                      (route) => route.isFirst,
                                    );
                                  },
                            icon: const Icon(Icons.home),
                            label: const Text('Go Home'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ), // Reduced padding
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Add bottom padding to ensure buttons are above system UI
                    SizedBox(height: MediaQuery.of(context).padding.bottom),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
