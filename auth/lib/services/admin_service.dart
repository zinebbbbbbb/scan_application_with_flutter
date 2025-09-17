import 'dart:convert';
import 'package:auth/models/admin_models.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AdminService {
  static const String baseUrl = 'http://10.0.2.2:8000'; // Replace with your URL

  // Get headers with token; refresh if needed
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('x-auth-access-token');

    print('DEBUG: Current token exists: ${token != null}');

    if (token == null || token.isEmpty) {
      print('DEBUG: No token found, attempting refresh...');
      final refreshed = await _refreshAccessToken();
      if (!refreshed) {
        print('DEBUG: Token refresh failed');
        return {'Content-Type': 'application/json'};
      }
      token = prefs.getString('x-auth-access-token');
      print('DEBUG: New token obtained');
    }

    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Refresh access token using refresh token
  static Future<bool> _refreshAccessToken() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? refreshToken = prefs.getString('x-auth-refresh-token');

    if (refreshToken == null || refreshToken.isEmpty) {
      print('DEBUG: No refresh token found');
      return false;
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/token/refresh/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'refresh': refreshToken}),
      );

      print('DEBUG: Refresh token response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        prefs.setString('x-auth-access-token', data['access']);
        return true;
      } else {
        print('DEBUG: Refresh failed: ${response.body}');
      }
    } catch (e) {
      print('DEBUG: Refresh error: $e');
    }
    return false;
  }

  // GET /admin/dashboard/
  static Future<AdminDashboard?> getDashboard() async {
    try {
      final headers = await _getHeaders();
      print(
        'DEBUG: Fetching dashboard from: $baseUrl/api/admin-panel/dashboard/',
      );

      final response = await http.get(
        Uri.parse('$baseUrl/api/admin-panel/dashboard/'),
        headers: headers,
      );

      print('DEBUG: Dashboard response status: ${response.statusCode}');
      print('DEBUG: Dashboard response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return AdminDashboard.fromJson(data);
      } else if (response.statusCode == 401) {
        print('DEBUG: Unauthorized - attempting token refresh');
        final refreshed = await _refreshAccessToken();
        if (refreshed) {
          return getDashboard(); // Retry with new token
        }
      }
      return null;
    } catch (e) {
      print('Error getting dashboard: $e');
      return null;
    }
  }

  // GET /admin/users/?search&status
  static Future<List<AdminUser>> getUsers({
    String? search,
    String? status,
  }) async {
    try {
      final headers = await _getHeaders();
      String url = '$baseUrl/api/admin-panel/users/';

      List<String> params = [];
      if (search != null && search.isNotEmpty) {
        params.add('search=${Uri.encodeComponent(search)}');
      }
      if (status != null && status.isNotEmpty && status != 'all') {
        params.add('status=${Uri.encodeComponent(status)}');
      }

      if (params.isNotEmpty) {
        url += '?${params.join('&')}';
      }

      print('DEBUG: Fetching users from: $url');
      print('DEBUG: Headers: ${headers.keys.toList()}');

      final response = await http.get(Uri.parse(url), headers: headers);

      print('DEBUG: Users response status: ${response.statusCode}');
      print('DEBUG: Users response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // Handle DRF paginated response
        List<dynamic> usersList;
        if (data is Map<String, dynamic>) {
          // This is the standard DRF paginated response format
          if (data.containsKey('results')) {
            usersList = data['results'] as List;
            print(
              'DEBUG: Found ${usersList.length} users in DRF paginated response',
            );
            print('DEBUG: Total count: ${data['count']}');
          } else {
            // Single object response or non-paginated
            print('DEBUG: Non-paginated Map response');
            return [];
          }
        } else if (data is List) {
          // Direct array response (shouldn't happen with ListAPIView but just in case)
          usersList = data;
          print(
            'DEBUG: Found ${usersList.length} users in direct array response',
          );
        } else {
          print('DEBUG: Unexpected response format: ${data.runtimeType}');
          return [];
        }

        // Convert to AdminUser objects
        List<AdminUser> users = [];
        for (var userJson in usersList) {
          try {
            users.add(AdminUser.fromJson(userJson));
          } catch (e) {
            print('DEBUG: Error parsing user: $e');
            print('DEBUG: User JSON: $userJson');
          }
        }

        return users;
      } else if (response.statusCode == 401) {
        print('DEBUG: Unauthorized - attempting token refresh');
        final refreshed = await _refreshAccessToken();
        if (refreshed) {
          return getUsers(
            search: search,
            status: status,
          ); // Retry with new token
        }
      } else if (response.statusCode == 403) {
        print('DEBUG: Forbidden - user might not have admin permissions');
      } else {
        print(
          'DEBUG: Users request failed: ${response.statusCode} - ${response.body}',
        );
      }

      return [];
    } catch (e) {
      print('Error getting users: $e');
      return [];
    }
  }

  // POST /admin/users/<user_id>/toggle-status/
  static Future<bool> toggleUserStatus(int userId) async {
    try {
      final headers = await _getHeaders();
      print('DEBUG: Toggling status for user $userId');

      final response = await http.post(
        Uri.parse('$baseUrl/api/admin-panel/users/$userId/toggle-status/'),
        headers: headers,
      );

      print('DEBUG: Toggle status response: ${response.statusCode}');
      print('DEBUG: Toggle status body: ${response.body}');

      if (response.statusCode == 401) {
        final refreshed = await _refreshAccessToken();
        if (refreshed) {
          return toggleUserStatus(userId); // Retry with new token
        }
      }

      return response.statusCode == 200;
    } catch (e) {
      print('Error toggling user status: $e');
      return false;
    }
  }

  // DELETE /admin/users/<pk>/delete/
  static Future<bool> deleteUser(int userId) async {
    try {
      final headers = await _getHeaders();
      print('DEBUG: Deleting user $userId');

      final response = await http.delete(
        Uri.parse('$baseUrl/api/admin-panel/users/$userId/delete/'),
        headers: headers,
      );

      print('DEBUG: Delete user response: ${response.statusCode}');
      print('DEBUG: Delete user body: ${response.body}');

      if (response.statusCode == 401) {
        final refreshed = await _refreshAccessToken();
        if (refreshed) {
          return deleteUser(userId); // Retry with new token
        }
      }

      return response.statusCode == 200;
    } catch (e) {
      print('Error deleting user: $e');
      return false;
    }
  }
}
