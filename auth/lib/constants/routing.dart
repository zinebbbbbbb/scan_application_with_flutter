import 'package:auth/home_screen.dart';
import 'package:auth/pages/sign_in_screen.dart';
import 'package:auth/pages/sign_up_screen.dart';
import 'package:auth/pages/reset_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:camera/camera.dart';

Route<dynamic> generateRoute(RouteSettings routeSettings) {
  switch (routeSettings.name) {
    case SignUpScreen.routeName:
      return MaterialPageRoute(
        settings: routeSettings,
        builder: (BuildContext context) => const SignUpScreen(),
      );

    case SignInScreen.routeName:
      return MaterialPageRoute(
        settings: routeSettings,
        builder: (BuildContext context) => const SignInScreen(),
      );

    case HomeScreen.routeName:
      final cameras = routeSettings.arguments as List<CameraDescription>?;
      return MaterialPageRoute(
        settings: routeSettings,
        builder: (BuildContext context) => HomeScreen(cameras: cameras ?? []),
      );

    case '/reset-password':
      final token = routeSettings.arguments as String?;
      if (token != null && token.isNotEmpty) {
        return MaterialPageRoute(
          settings: routeSettings,
          builder: (BuildContext context) => ResetPasswordScreen(token: token),
        );
      } else {
        // If no token or empty token, redirect to sign in
        print('Reset password route accessed without valid token');
        return MaterialPageRoute(
          settings: routeSettings,
          builder: (BuildContext context) => const SignInScreen(),
        );
      }

    default:
      return MaterialPageRoute(
        builder: (BuildContext context) => Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.red,
            title: const Text('Page Not Found'),
          ),
          body: Center(
            child: Text(
              'Page Not Found',
              style: GoogleFonts.sansita(
                fontSize: 60,
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
  }
}
