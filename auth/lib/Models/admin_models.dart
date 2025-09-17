class AdminDashboard {
  final int totalUsers;
  final int activeUsers;
  final int inactiveUsers;
  final int newUsersToday;
  final int newUsersWeek;
  final String adminName;

  AdminDashboard({
    required this.totalUsers,
    required this.activeUsers,
    required this.inactiveUsers,
    required this.newUsersToday,
    required this.newUsersWeek,
    required this.adminName,
  });

  factory AdminDashboard.fromJson(Map<String, dynamic> json) {
    return AdminDashboard(
      totalUsers: json['total_users'] ?? 0,
      activeUsers: json['active_users'] ?? 0,
      inactiveUsers: json['inactive_users'] ?? 0,
      newUsersToday: json['new_users_today'] ?? 0,
      newUsersWeek: json['new_users_week'] ?? 0,
      adminName: json['admin_name'] ?? '',
    );
  }
}

class AdminUser {
  final int id;
  final String email;
  final String name;
  final bool isActive;
  final bool isStaff;
  final DateTime dateJoined;
  final DateTime? lastLogin;

  AdminUser({
    required this.id,
    required this.email,
    required this.name,
    required this.isActive,
    required this.isStaff,
    required this.dateJoined,
    this.lastLogin,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    return AdminUser(
      id: json['id'],
      email: json['email'] ?? '',
      name: json['name'] ?? '',
      isActive: json['is_active'] ?? false,
      isStaff: json['is_staff'] ?? false,
      dateJoined: DateTime.parse(json['date_joined']),
      lastLogin: json['last_login'] != null
          ? DateTime.parse(json['last_login'])
          : null,
    );
  }
}
