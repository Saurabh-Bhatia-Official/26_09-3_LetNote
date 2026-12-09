class AuthSession {
  final String userId;
  final String fullName;
  final String username;

  const AuthSession({
    required this.userId,
    required this.fullName,
    required this.username,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        userId: json['userId'].toString(),
        fullName: (json['fullName'] ?? '').toString(),
        username: (json['username'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'fullName': fullName,
        'username': username,
      };
}
