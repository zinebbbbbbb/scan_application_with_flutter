import 'dart:convert';
import 'package:auth/Models/user.dart';
import 'package:auth/constants/global_url.dart';
import 'package:auth/constants/http_error_handling.dart';
import 'package:auth/controllers/controllers.dart';
import 'package:auth/home_screen.dart';
import 'package:auth/widgets/custom_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SignInService {
  Future<void> signInUser({
    required BuildContext context,
    required String email,
    required String password,
  }) async {
    try {
      Uri uri = Uri.parse('${GlobalUrl.url}/api/login/');
      Response response = await post(
        uri,
        body: json.encode({'email': email, 'password': password}),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
      );

      HttpErrorHandling.handleHttpError(
        context: context,
        response: response,
        onSuccess: () async {
          final decoded = json.decode(response.body);

          // Set user
          User user = User.fromMap(decoded['data']);
          userController.setUser(user: user);

          // Save tokens
          final String accessToken = decoded['tokens']['access'];
          final String refreshToken = decoded['tokens']['refresh'];

          SharedPreferences prefs = await SharedPreferences.getInstance();
          prefs.setString('x-auth-access-token', accessToken);
          prefs.setString('x-auth-refresh-token', refreshToken);

          // Navigate to home
          await Navigator.pushNamedAndRemoveUntil(
            context,
            HomeScreen.routeName,
            (route) => false,
          );
        },
      );
    } catch (error) {
      CustomSnackBar.showSnackBar(context: context, text: error.toString());
    }
  }

  Future<bool> isTokenValid({required BuildContext context}) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? accessToken = prefs.getString('x-auth-access-token');

    if (accessToken == null || accessToken.isEmpty) return false;

    Uri uri = Uri.parse('${GlobalUrl.url}/api/verify-token/');
    Response response = await post(
      uri,
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: json.encode({'token': accessToken}),
    );

    return response.statusCode == 200;
  }

  Future<void> getUserData({required BuildContext context}) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? accessToken = prefs.getString('x-auth-access-token');

    if (accessToken == null || accessToken.isEmpty) return;

    // First check if current access token is valid
    if (await isTokenValid(context: context)) {
      Uri uri = Uri.parse("${GlobalUrl.url}/api/user-details/");
      Response response = await get(
        uri,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $accessToken',
        },
      );

      if (response.statusCode == 200) {
        User user = User.fromJson(response.body);
        userController.setUser(user: user);
      } else if (response.statusCode == 401) {
        // Access token invalid, try refresh
        final refreshed = await getNewTokensUsingRefreshToken(context: context);
        if (refreshed) {
          await getUserData(context: context); // Retry after refreshing token
        }
      }
    } else {
      final refreshed = await getNewTokensUsingRefreshToken(context: context);
      if (refreshed) {
        await getUserData(context: context); // Retry again
      }
    }
  }

  Future<bool> getNewTokensUsingRefreshToken({
    required BuildContext context,
  }) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? refreshToken = prefs.getString('x-auth-refresh-token');

    if (refreshToken == null || refreshToken.isEmpty) return false;

    Uri uri = Uri.parse("${GlobalUrl.url}/api/token/refresh/");
    Response response = await post(
      uri,
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: json.encode({'refresh': refreshToken}),
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final String newAccessToken = decoded['access'];
      prefs.setString('x-auth-access-token', newAccessToken);
      return true;
    } else {
      return false;
    }
  }
}
