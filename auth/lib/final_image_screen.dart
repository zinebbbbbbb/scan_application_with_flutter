import 'package:auth/database/counter_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:developer';
import 'package:auth/database/counter_model.dart';

class FinalImageScreen extends StatefulWidget {
  final String imagePath;
  final String? extractedText;
  final Counter? counter;

  const FinalImageScreen({
    super.key,
    required this.imagePath,
    this.extractedText,
    this.counter,
  });

  @override
  State<FinalImageScreen> createState() => _FinalImageScreenState();
}

class _FinalImageScreenState extends State<FinalImageScreen> {
  late TextEditingController _textController;
  String filteredNumbers = '';
  bool isProcessing = false;
  Counter? currentCounter; // Keep track of the current counter

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.extractedText ?? '');
    currentCounter = widget.counter;
    _extractNumbers();
    _validateImageFile();
    _logDebugInfo();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _logDebugInfo() {
    log('=== FINAL IMAGE SCREEN INIT DEBUG ===');
    log('Image path: ${widget.imagePath}');
    log('Counter: ${currentCounter?.toMap()}');
    log('Extracted text: "${widget.extractedText}"');
    log('Filtered numbers: "$filteredNumbers"');
    log('=====================================');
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

  void _extractNumbers() {
    if (widget.extractedText != null && widget.extractedText!.isNotEmpty) {
      // Extract ALL digits from the text, ignoring spaces and other characters
      final RegExp digitRegex = RegExp(r'\d');
      final matches = digitRegex.allMatches(widget.extractedText!);

      // Concatenate all digits found into one continuous string
      filteredNumbers = matches.map((match) => match.group(0)!).join('');

      // If no digits found with simple regex, try the permissive approach
      if (filteredNumbers.isEmpty) {
        final permissiveRegex = RegExp(r'[0-9]');
        final permissiveMatches = permissiveRegex.allMatches(
          widget.extractedText!,
        );
        filteredNumbers = permissiveMatches
            .map((match) => match.group(0)!)
            .join('');
      }

      log(
        'FinalScreen _extractNumbers: Input="${widget.extractedText}", Output="$filteredNumbers"',
      );
    }
  }

  Future<void> _copyToClipboard(String text, BuildContext context) async {
    if (text.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Text copied to clipboard!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  Future<void> _saveCounterValue() async {
    log('=== SAVE COUNTER VALUE DEBUG START ===');

    // Pre-flight checks
    if (currentCounter == null) {
      log('ERROR: currentCounter is null');
      _showError('Error: No counter selected');
      return;
    }

    if (currentCounter!.id == null) {
      log('ERROR: Counter ID is null. Counter: ${currentCounter!.toMap()}');
      _showError('Error: Counter has no ID. This may be a database issue.');
      return;
    }

    if (filteredNumbers.trim().isEmpty) {
      log('ERROR: No numbers to save');
      _showError(
        'Error: No numbers found to save. Please extract numbers first.',
      );
      return;
    }

    final valueToSave = filteredNumbers.trim();
    log(
      'About to save: Counter ID=${currentCounter!.id}, Name="${currentCounter!.name}", Value="$valueToSave"',
    );

    setState(() {
      isProcessing = true;
    });

    try {
      // First, let's verify the counter exists in the database
      final existingCounter = await CounterDB.getCounterById(
        currentCounter!.id!,
      );
      if (existingCounter == null) {
        log(
          'ERROR: Counter not found in database with ID: ${currentCounter!.id}',
        );
        _showError(
          'Error: Counter not found in database. Please refresh and try again.',
        );
        return;
      }

      log('Counter found in database: ${existingCounter.toMap()}');

      // Now attempt the update
      final success = await CounterDB.updateCounterValue(
        currentCounter!.id!,
        valueToSave,
      );

      if (success) {
        log('Database update successful');

        // Update the local counter object
        currentCounter!.value = valueToSave;

        // Verify the update worked
        final verifyCounter = await CounterDB.getCounterById(
          currentCounter!.id!,
        );
        log('Verification: ${verifyCounter?.toMap()}');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('✅ ${currentCounter!.name} value saved successfully!'),
                  Text(
                    'Value: $valueToSave',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );

          // Optional: Navigate back after successful save
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              Navigator.popUntil(context, (route) => route.isFirst);
            }
          });
        }

        log('SUCCESS: Counter value saved and verified');
      } else {
        log('ERROR: Database update returned false');
        _showError(
          'Failed to save counter value. Database update returned false.',
        );
      }
    } catch (e, stackTrace) {
      log('ERROR saving counter value: $e');
      log('Stack trace: $stackTrace');
      _showError('Error saving counter value: $e');
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
        });
      }
      log('=== SAVE COUNTER VALUE DEBUG END ===');
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Retry',
            textColor: Colors.white,
            onPressed: () => _saveCounterValue(),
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
          currentCounter != null
              ? 'Final Result - ${currentCounter!.name}'
              : 'Final Result',
        ),
        backgroundColor: Colors.green,
        actions: [
          // Debug action (can be removed in production)
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Debug Info'),
                  content: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Counter ID: ${currentCounter?.id}'),
                        Text('Counter Name: ${currentCounter?.name}'),
                        Text('Current Value: ${currentCounter?.value}'),
                        Text('Extracted Text: "${widget.extractedText}"'),
                        Text('Filtered Numbers: "$filteredNumbers"'),
                        Text('Image Path: ${widget.imagePath}'),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Final Results'),
                  content: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Available actions:'),
                      Text('• Edit the text if corrections needed'),
                      Text('• Copy extracted text or numbers'),
                      Text('• Save counter value to database'),
                      Text('• Take a new photo or go home'),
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
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Counter info bar
              if (currentCounter != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.speed,
                            color: Colors.green,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              currentCounter!.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ),
                          // Show counter ID for debugging
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'ID: ${currentCounter!.id ?? "NULL"}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (currentCounter!.value != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Previous value: ${currentCounter!.value}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                      if (filteredNumbers.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'New value: $filteredNumbers',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              // Image section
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

              // Numbers section (if available)
              if (filteredNumbers.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.blue.shade300),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.blue.shade50,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.filter_9_plus, color: Colors.blue),
                              SizedBox(width: 8),
                              Text(
                                'Extracted Numbers:',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, color: Colors.blue),
                            onPressed: () =>
                                _copyToClipboard(filteredNumbers, context),
                            tooltip: 'Copy numbers',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Make numbers editable
                      TextFormField(
                        initialValue: filteredNumbers,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Edit extracted numbers if needed',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                        onChanged: (value) {
                          setState(() {
                            filteredNumbers = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Text section (if available) - Changed to fixed height instead of Expanded
              if (widget.extractedText != null &&
                  widget.extractedText!.isNotEmpty) ...[
                Container(
                  height: 200, // Fixed height instead of Expanded
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.green.shade300),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.green.shade50,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'All Extracted Text:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, color: Colors.green),
                            onPressed: () =>
                                _copyToClipboard(_textController.text, context),
                            tooltip: 'Copy all text',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            hintText: 'Edit extracted text if needed...',
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          style: const TextStyle(fontSize: 14, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  height: 100, // Fixed height instead of Expanded
                  child: const Center(
                    child: Text(
                      'No text was extracted from the image.',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
              ],

              // Action buttons
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // Save counter value button (if counter is present)
                    if (currentCounter != null && !isProcessing) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: filteredNumbers.trim().isNotEmpty
                              ? _saveCounterValue
                              : null,
                          icon: const Icon(Icons.save),
                          label: Text('Save ${currentCounter!.name} Value'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            textStyle: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Processing indicator
                    if (isProcessing) ...[
                      SizedBox(
                        width: double.infinity,
                        child: Card(
                          color: Colors.blue,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                const CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Saving counter value...',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                      if (currentCounter != null)
                                        Text(
                                          'For: ${currentCounter!.name}',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Navigation buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isProcessing
                                ? null
                                : () => Navigator.popUntil(
                                    context,
                                    (route) => route.isFirst,
                                  ),
                            icon: const Icon(Icons.home),
                            label: const Text('Go Home'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isProcessing
                                ? null
                                : () {
                                    Navigator.popUntil(
                                      context,
                                      (route) =>
                                          route.settings.name == '/home' ||
                                          route.isFirst,
                                    );
                                  },
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Take New'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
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
