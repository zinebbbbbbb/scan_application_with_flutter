import 'package:auth/Models/user.dart';
import 'package:get/get.dart';

class UserController extends GetxController {
  final Rx<User> _user = const User(
    id: '',
    name: '',
    email: '',
    password: '',
    isAdmin: false,
  ).obs;

  User get user => _user.value;

  void setUser({required User user}) {
    _user.value = user;
  }
}
