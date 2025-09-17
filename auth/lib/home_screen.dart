import 'package:auth/database/csv_loader.dart';
import 'package:auth/pages/sign_in_screen.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer';
import 'camera_screen.dart';
import 'image_cropper_screen.dart';
import 'controllers/controllers.dart';
import 'pages/admin_dashboard_screen.dart';
import 'package:auth/database/counter_db.dart';
import 'package:auth/database/counter_model.dart';
import 'dart:async';
import 'dart:io';

class HomeScreen extends StatefulWidget {
  static const String routeName = '/home';
  final List<CameraDescription> cameras;

  const HomeScreen({super.key, required this.cameras});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Counter> counters = [];
  List<Counter> filteredCounters = [];
  bool isLoadingCounters = false;
  Counter? selectedCounter;

  // Filter variables
  String? selectedCity;
  String? selectedNeighborhood;
  bool? showCompleteOnly;
  List<String> availableCities = [];
  List<String> availableNeighborhoods = [];
  Map<String, int> stats = {'total': 0, 'complete': 0, 'incomplete': 0};

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    setState(() {
      isLoadingCounters = true;
    });

    try {
      await CSVLoader.loadCSV('assets/counters.csv');
      await _loadCounters();
      await _loadFilterOptions();
      await _loadStats();
    } catch (e) {
      log('Error initializing data: $e');
    } finally {
      setState(() {
        isLoadingCounters = false;
      });
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final cities = await CounterDB.getCities();
      final neighborhoods = await CounterDB.getNeighborhoods(
        city: selectedCity,
      );

      setState(() {
        availableCities = cities;
        availableNeighborhoods = neighborhoods;
      });
    } catch (e) {
      log('Error loading filter options: $e');
    }
  }

  Future<void> _loadStats() async {
    try {
      final statistics = await CounterDB.getCounterStats();
      setState(() {
        stats = statistics;
      });
    } catch (e) {
      log('Error loading stats: $e');
    }
  }

  Future<void> _loadCounters() async {
    log('Loading counters from database...');
    try {
      // Apply filters
      final data = await CounterDB.getCounters(
        city: selectedCity,
        neighborhood: selectedNeighborhood,
        isComplete: showCompleteOnly,
      );

      log('Loaded ${data.length} counters from database');

      setState(() {
        counters = data;
        filteredCounters = data;
      });
    } catch (e, stackTrace) {
      log('Error loading counters: $e');
      log('Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading counters: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _applyFilters() {
    _loadCounters();
    _loadStats();
  }

  void _resetFilters() {
    setState(() {
      selectedCity = null;
      selectedNeighborhood = null;
      showCompleteOnly = null;
    });
    _applyFilters();
    _loadFilterOptions();
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Filter Counters'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // City filter
                    const Text(
                      'City:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: selectedCity,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Select city',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All Cities'),
                        ),
                        ...availableCities.map(
                          (city) => DropdownMenuItem<String>(
                            value: city,
                            child: Text(city),
                          ),
                        ),
                      ],
                      onChanged: (value) async {
                        setDialogState(() {
                          selectedCity = value;
                          selectedNeighborhood =
                              null; // Reset neighborhood when city changes
                        });

                        // Reload neighborhoods for selected city
                        final neighborhoods = await CounterDB.getNeighborhoods(
                          city: selectedCity,
                        );
                        setDialogState(() {
                          availableNeighborhoods = neighborhoods;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Neighborhood filter
                    const Text(
                      'Neighborhood:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: selectedNeighborhood,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Select neighborhood',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All Neighborhoods'),
                        ),
                        ...availableNeighborhoods.map(
                          (neighborhood) => DropdownMenuItem<String>(
                            value: neighborhood,
                            child: Text(neighborhood),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedNeighborhood = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Completion status filter
                    const Text(
                      'Status:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<bool?>(
                      value: showCompleteOnly,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Filter by completion',
                      ),
                      items: const [
                        DropdownMenuItem<bool?>(
                          value: null,
                          child: Text('All Counters'),
                        ),
                        DropdownMenuItem<bool?>(
                          value: true,
                          child: Text('Complete Only'),
                        ),
                        DropdownMenuItem<bool?>(
                          value: false,
                          child: Text('Incomplete Only'),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          showCompleteOnly = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _resetFilters();
                    Navigator.pop(context);
                  },
                  child: const Text('Reset'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {}); // Update main state with dialog values
                    _applyFilters();
                    Navigator.pop(context);
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _pickImageFromGallery(
    BuildContext context,
    Counter? counter,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      log('Picking image from gallery for counter: ${counter?.name}');

      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (pickedFile != null) {
        if (!mounted) return;

        final imagePath = pickedFile.path;
        final file = File(imagePath);

        if (!file.existsSync()) {
          if (mounted) {
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Selected image file not found. Please try again.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        try {
          await navigator.push(
            MaterialPageRoute(
              builder: (context) =>
                  ImageCropperScreen(imagePath: imagePath, counter: counter),
            ),
          );

          log('Returned from OCR flow, refreshing counters...');
          await _loadCounters();
          await _loadStats();
        } catch (e) {
          log('Navigation error: $e');
          if (mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text('Navigation error: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e, stackTrace) {
      log('Gallery pick error: $e');
      log('Stack trace: $stackTrace');
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Error picking image: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _openCamera(Counter counter) async {
    try {
      log('Opening camera for counter: ${counter.name}');

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Camera(selectedCounter: counter),
        ),
      );

      log('Returned from camera flow, refreshing counters...');
      await _loadCounters();
      await _loadStats();
    } catch (e) {
      log('Camera navigation error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening camera: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showImageSourceBottomSheet(Counter counter) {
    showModalBottomSheet(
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
                      Text(
                        'Counter: ${counter.name}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                      if (counter.city != null ||
                          counter.neighborhood != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          '${counter.city ?? ''} ${counter.neighborhood ?? ''}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'Select Image Source',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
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
                            onTap: () {
                              Navigator.pop(context);
                              _openCamera(counter);
                            },
                          ),
                          _buildSourceOption(
                            context: context,
                            icon: Icons.photo_library,
                            label: 'Gallery',
                            color: Colors.green,
                            onTap: () {
                              Navigator.pop(context);
                              _pickImageFromGallery(context, counter);
                            },
                          ),
                          const SizedBox(
                            width: 20,
                          ), // ✅ keep it inside children
                        ],
                      ),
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

  Widget _buildSourceOption({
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
        height: 100,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 35, color: color),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> logoutUser() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('x-auth-access-token');
      await prefs.remove('x-auth-refresh-token');

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        SignInScreen.routeName,
        (route) => false,
      );
    } catch (e) {
      print('Logout error: $e');
    }
  }

  void showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              logoutUser();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = userController.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Counter Reading App'),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
            tooltip: 'Filter counters',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadCounters();
              _loadStats();
              _loadFilterOptions();
            },
            tooltip: 'Refresh counters',
          ),
          PopupMenuButton<String>(
            onSelected: (String value) {
              if (value == 'logout') {
                showLogoutConfirmation();
              } else if (value == 'admin') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AdminDashboardScreen(),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if (user.isAdmin) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.purple,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const Divider(),
                  ],
                ),
              ),
              if (user.isAdmin)
                const PopupMenuItem<String>(
                  value: 'admin',
                  child: Row(
                    children: [
                      Icon(Icons.admin_panel_settings, color: Colors.purple),
                      SizedBox(width: 8),
                      Text('Admin Panel'),
                    ],
                  ),
                ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: user.isAdmin
                        ? Colors.purple
                        : Colors.white,
                    child: Text(
                      user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                      style: TextStyle(
                        color: user.isAdmin ? Colors.white : Colors.blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Statistics section
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'Welcome, ${user.name}!',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (user.isAdmin) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatCard('Total', stats['total']!, Colors.blue),
                      _buildStatCard(
                        'Complete',
                        stats['complete']!,
                        Colors.green,
                      ),
                      _buildStatCard(
                        'Pending',
                        stats['incomplete']!,
                        Colors.orange,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Active filters display
            if (selectedCity != null ||
                selectedNeighborhood != null ||
                showCompleteOnly != null) ...[
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.filter_list,
                          size: 16,
                          color: Colors.orange,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Active Filters:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _resetFilters,
                          child: const Text('Clear All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (selectedCity != null)
                          Chip(
                            label: Text('City: $selectedCity'),
                            onDeleted: () {
                              setState(() {
                                selectedCity = null;
                              });
                              _applyFilters();
                            },
                          ),
                        if (selectedNeighborhood != null)
                          Chip(
                            label: Text('Area: $selectedNeighborhood'),
                            onDeleted: () {
                              setState(() {
                                selectedNeighborhood = null;
                              });
                              _applyFilters();
                            },
                          ),
                        if (showCompleteOnly != null)
                          Chip(
                            label: Text(
                              showCompleteOnly!
                                  ? 'Complete Only'
                                  : 'Incomplete Only',
                            ),
                            onDeleted: () {
                              setState(() {
                                showCompleteOnly = null;
                              });
                              _applyFilters();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Counters list
            Expanded(
              child: isLoadingCounters
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('Loading counters...'),
                        ],
                      ),
                    )
                  : filteredCounters.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.inbox, size: 64, color: Colors.grey),
                          const SizedBox(height: 16),
                          Text(
                            selectedCity != null ||
                                    selectedNeighborhood != null ||
                                    showCompleteOnly != null
                                ? 'No counters match the current filters'
                                : 'No counters found',
                            style: const TextStyle(
                              fontSize: 18,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _showFilterDialog,
                            child: const Text('Adjust Filters'),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        // Header
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          color: Colors.grey[200],
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'Counter Info',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Value',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  'Action',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 0),

                        // Counter list
                        Expanded(
                          child: ListView.builder(
                            itemCount: filteredCounters.length,
                            itemBuilder: (context, index) {
                              final counter = filteredCounters[index];
                              return Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Colors.grey[300]!,
                                    ),
                                  ),
                                  color: counter.isComplete
                                      ? Colors.green.shade50
                                      : null,
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    counter.name,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                ),
                                                Icon(
                                                  counter.isComplete
                                                      ? Icons.check_circle
                                                      : Icons
                                                            .radio_button_unchecked,
                                                  color: counter.isComplete
                                                      ? Colors.green
                                                      : Colors.grey,
                                                  size: 20,
                                                ),
                                              ],
                                            ),
                                            if (counter.city != null ||
                                                counter.neighborhood !=
                                                    null) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                '${counter.city ?? ''} ${counter.neighborhood ?? ''}'
                                                    .trim(),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ],
                                            if (counter.imagePath != null) ...[
                                              const SizedBox(height: 4),
                                              const Row(
                                                children: [
                                                  Icon(
                                                    Icons.image,
                                                    size: 16,
                                                    color: Colors.green,
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'Has image',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.green,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          counter.value ?? 'Not set',
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: counter.value != null
                                                ? Colors.black87
                                                : Colors.grey,
                                            fontWeight: counter.value != null
                                                ? FontWeight.w500
                                                : FontWeight.normal,
                                          ),
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow
                                              .ellipsis, // Prevents text wrapping
                                          softWrap:
                                              false, // Forces text to stay on one line
                                          maxLines:
                                              1, // Ensures only one line is used
                                        ),
                                      ),
                                      SizedBox(
                                        width: 80,
                                        child: ElevatedButton(
                                          onPressed: () =>
                                              _showImageSourceBottomSheet(
                                                counter,
                                              ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.blue,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            minimumSize: const Size(60, 32),
                                            textStyle: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                          child: const Text('Read'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, int value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            value.toString(),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(label, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}
