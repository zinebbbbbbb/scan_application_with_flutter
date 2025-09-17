import 'package:auth/constants/routing.dart';
import 'package:auth/controllers/token_controller.dart';
import 'package:auth/controllers/user_controller.dart';
import 'package:auth/home_screen.dart';
import 'package:auth/pages/sign_in_screen.dart';
import 'package:auth/pages/reset_password_screen.dart';
import 'package:auth/services/sign_in_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:camera/camera.dart';
import 'dart:async';
import 'package:app_links/app_links.dart';

void main() async {
  // Ensure that plugin services are initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize cameras
  final cameras = await availableCameras();

  // Initialize UserController before the app starts
  Get.put(UserController());

  runApp(MyApp(cameras: cameras));
}

class MyApp extends StatefulWidget {
  final List<CameraDescription> cameras;

  const MyApp({super.key, required this.cameras});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final SignInService _signInService = SignInService();
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    getUserData();
    _initDeepLinks();
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void getUserData() async {
    await _signInService.getUserData(context: context);
    final tokenController = Get.find<TokenController>();
    if (tokenController.accessTokenCounter == 1) {
      await _signInService.getUserData(context: context);
    }

    setState(() {});
  }

  void _initDeepLinks() async {
    _appLinks = AppLinks();

    // Listen for deep links when app is running
    _linkSubscription = _appLinks.uriLinkStream.listen(
      (Uri uri) {
        print('App is running - received deep link: ${uri.toString()}');
        _handleDeepLink(uri.toString());
      },
      onError: (err) {
        print('Deep link error while app running: $err');
      },
    );

    // Handle deep link when app starts from closed state
    try {
      final Uri? initialLink = await _appLinks.getInitialLink();
      if (initialLink != null) {
        print(
          'App was closed - received initial deep link: ${initialLink.toString()}',
        );
        // Wait a bit for the app to fully initialize
        Future.delayed(Duration(milliseconds: 1000), () {
          _handleDeepLink(initialLink.toString());
        });
      }
    } catch (e) {
      print('Failed to get initial link: $e');
    }
  }

  void _handleDeepLink(String link) {
    print('Received deep link: $link');

    if (link.startsWith('authapp://reset-password')) {
      final uri = Uri.parse(link);

      // Handle both query parameter (?token=xxx) and path parameter (/token)
      String? token;

      // First try path segments (for URLs like authapp://reset-password/abc123)
      if (uri.pathSegments.isNotEmpty) {
        token = uri.pathSegments.last;
      }

      // If no path segments, try query parameter (for URLs like authapp://reset-password?token=abc123)
      if (token == null || token.isEmpty) {
        token = uri.queryParameters['token'];
      }

      if (token != null && token.isNotEmpty) {
        print('Navigating to reset password with token: $token');

        // Wait a moment to ensure app is ready
        Future.delayed(Duration(milliseconds: 500), () {
          navigatorKey.currentState?.pushNamed(
            '/reset-password',
            arguments: token,
          );
        });
      } else {
        print('No token found in deep link: $link');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Counter Reading App',
      theme: ThemeData(primarySwatch: Colors.blue),
      navigatorKey: navigatorKey, // Navigator key for deep linking
      onGenerateRoute: (RouteSettings routeSettings) =>
          generateRoute(routeSettings),
      debugShowCheckedModeBanner: false,
      home: Get.find<UserController>().user.email.isNotEmpty
          ? HomeScreen(cameras: widget.cameras)
          : const SignInScreen(),
    );
  }
}
