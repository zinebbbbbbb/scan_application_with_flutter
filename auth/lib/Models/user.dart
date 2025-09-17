import 'dart:convert';

class User {
  final String id;
  final String name;
  final String email;
  final String password;
  final bool isAdmin;
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.isAdmin,
  });

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      isAdmin: map['is_admin'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'password': password,
      'is_admin': isAdmin,
    };
  }

  User.empty() : id = '', email = '', name = '', password = '', isAdmin = false;
  factory User.fromJson(String source) {
    return User.fromMap(json.decode(source));
  }
  bool get isEmpty => email.isEmpty;
  String toJson() {
    return json.encode(toMap());
  }
}
