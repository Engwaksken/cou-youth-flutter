import 'package:flutter/foundation.dart';

/// A role the signed-in person holds, e.g. "Diocesan Admin · Namirembe Diocese".
class AccountRole {
  const AccountRole({required this.role, required this.label, this.unit});

  final String role;
  final String label;
  final String? unit;

  String get display => unit == null || unit!.isEmpty ? label : '$label · $unit';
}

/// What kind of account is signed in, from the platform's `account` block.
///
/// Youth, leaders and other staff all use the same app. Leaders and admins also
/// get a "Leader tools" section; staff accounts may have no youth profile.
class AccountInfo {
  const AccountInfo({
    this.isAdmin = false,
    this.roles = const [],
    this.hasYouthProfile = true,
    this.canViewYouthProgress = false,
    this.adminUrl,
  });

  factory AccountInfo.fromJson(Map<String, dynamic> json) {
    final roles = json['roles'] is List
        ? (json['roles'] as List)
            .whereType<Map>()
            .map((item) => AccountRole(
                  role: '${item['role'] ?? ''}',
                  label: '${item['label'] ?? item['role'] ?? ''}',
                  unit: item['unit'] == null ? null : '${item['unit']}',
                ))
            .toList()
        : const <AccountRole>[];
    final adminUrl = '${json['admin_url'] ?? ''}'.trim();

    return AccountInfo(
      isAdmin: json['is_admin'] == true,
      roles: roles,
      hasYouthProfile: json['has_youth_profile'] != false,
      canViewYouthProgress: json['can_view_youth_progress'] == true,
      adminUrl: adminUrl.isEmpty ? null : adminUrl,
    );
  }

  final bool isAdmin;
  final List<AccountRole> roles;
  final bool hasYouthProfile;
  final bool canViewYouthProgress;
  final String? adminUrl;

  /// Leaders see the "Leader tools" section.
  bool get hasLeaderTools => isAdmin;
}

class AccountService {
  AccountService._();

  /// The signed-in account, or null when signed out or not yet known.
  static final ValueNotifier<AccountInfo?> current = ValueNotifier<AccountInfo?>(null);

  /// Reads the `account` block from a sign-in or `/me` response, if there is one.
  static void updateFrom(Map<String, dynamic> response) {
    final account = response['account'];
    if (account is Map) {
      current.value = AccountInfo.fromJson(Map<String, dynamic>.from(account));
    }
  }

  static void clear() => current.value = null;
}
