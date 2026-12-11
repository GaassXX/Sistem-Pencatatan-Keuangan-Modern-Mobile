class User {
  final int? id;
  final String name;
  final String email;
  final String? phone;
  final String? role;
  final String? avatarUrl;
  final bool isVerified;
  final bool hasGoogle;

  User({
    this.id,
    required this.name,
    required this.email,
    this.phone,
    this.role,
    this.avatarUrl,
    this.isVerified = true,
    this.hasGoogle = false,
  });

  User copyWith({
    int? id,
    String? name,
    String? email,
    String? phone,
    String? role,
    String? avatarUrl,
    bool? isVerified,
    bool? hasGoogle,
    bool clearAvatar = false,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      isVerified: isVerified ?? this.isVerified,
      hasGoogle: hasGoogle ?? this.hasGoogle,
    );
  }

  static String _sanitizeText(dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty || text == '-') return '';
    return text;
  }

  factory User.fromJson(Map<String, dynamic> json) {
    String? role;
    final rawRole = json['role']?.toString().trim();
    if (rawRole != null && rawRole.isNotEmpty) {
      role = rawRole;
    } else {
      final roles = json['roles'];
      if (roles is List && roles.isNotEmpty) {
        final firstRole = roles.first;
        if (firstRole is Map) {
          role = firstRole['name']?.toString();
        } else {
          role = firstRole.toString();
        }
      }
    }

    final rawVerified = json['is_verified'];
    final isVerified = rawVerified is bool
        ? rawVerified
        : (rawVerified == null
            ? true
            : rawVerified.toString().toLowerCase() == 'true' ||
                rawVerified.toString() == '1');

    final rawHasGoogle = json['has_google'];
    final hasGoogle = rawHasGoogle is bool
        ? rawHasGoogle
        : (rawHasGoogle != null &&
            (rawHasGoogle.toString().toLowerCase() == 'true' ||
                rawHasGoogle.toString() == '1'));

    return User(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? ''),
      name: _sanitizeText(json['name']),
      email: _sanitizeText(json['email']),
      phone: json['phone']?.toString(),
      role: role,
      avatarUrl: json['avatar_url']?.toString(),
      isVerified: isVerified,
      hasGoogle: hasGoogle,
    );
  }
}