import 'package:auth/Models/user.dart';
import 'package:auth/constants/global_url.dart';
import 'package:auth/constants/http_error_handling.dart';
import 'package:auth/pages/sign_in_screen.dart';
import 'package:auth/widgets/custom_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart';

class SignUpService {
  Future<void> signUpUser({
    required BuildContext context,
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      Uri uri = Uri.parse('${GlobalUrl.url}/api/register/');
      User user = User(
        id: '',
        name: name,
        email: email,
        password: password,
        isAdmin: false,
      );
      Response response = await post(
        uri,
        body: user.toJson(),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
      );
      HttpErrorHandling.handleHttpError(
        context: context,
        response: response,
        onSuccess: () async {
          CustomSnackBar.showSnackBar(
            context: context,
            text: 'User Register sucessfully. Login with the same credential',
          );
          await Navigator.pushNamedAndRemoveUntil(
            context,
            SignInScreen.routeName,
            (route) => false,
          );
        },
      );
    } catch (error) {
      CustomSnackBar.showSnackBar(context: context, text: error.toString());
    }
  }
}
