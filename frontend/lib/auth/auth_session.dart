class AuthSession {
  final String userId;
  final String fullName;
  final String username;
  final bool isDemo;
  final String? apiAccessToken;
  final String? apiRefreshToken;
  final String? apiEmail;
  final String? lastLoginAt;

  const AuthSession({
    required this.userId,
    required this.fullName,
    required this.username,
    this.isDemo = false,
    this.apiAccessToken,
    this.apiRefreshToken,
    this.apiEmail,
    this.lastLoginAt,
  });

  /// Whether this session has a server account that can synchronise data.
  bool get canSync =>
      !isDemo && apiAccessToken != null && apiAccessToken!.isNotEmpty;

  AuthSession copyWith({
    String? apiAccessToken,
    String? apiRefreshToken,
    String? apiEmail,
    String? lastLoginAt,
  }) => AuthSession(
    userId: userId,
    fullName: fullName,
    username: username,
    isDemo: isDemo,
    apiAccessToken: apiAccessToken ?? this.apiAccessToken,
    apiRefreshToken: apiRefreshToken ?? this.apiRefreshToken,
    apiEmail: apiEmail ?? this.apiEmail,
    lastLoginAt: lastLoginAt ?? this.lastLoginAt,
  );

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    userId: json['userId'].toString(),
    fullName: (json['fullName'] ?? '').toString(),
    username: (json['username'] ?? '').toString(),
    isDemo: json['isDemo'] == true,
    apiAccessToken: json['apiAccessToken'] as String?,
    apiRefreshToken: json['apiRefreshToken'] as String?,
    apiEmail: json['apiEmail'] as String?,
    lastLoginAt: json['lastLoginAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'fullName': fullName,
    'username': username,
    'isDemo': isDemo,
    'apiAccessToken': apiAccessToken,
    'apiRefreshToken': apiRefreshToken,
    'apiEmail': apiEmail,
    'lastLoginAt': lastLoginAt,
  };
}
