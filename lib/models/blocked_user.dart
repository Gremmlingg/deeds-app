import '../config/api_config.dart';

class BlockedUser {
  final int id;
  final String nickname;
  final String? profilePhoto;
  final String? avatarUrl;
  final String? createdAt;

  BlockedUser({
    required this.id,
    required this.nickname,
    this.profilePhoto,
    this.avatarUrl,
    this.createdAt,
  });

  factory BlockedUser.fromJson(Map<String, dynamic> json) {
    return BlockedUser(
      id: json['id'] is int
          ? json['id']
          : (json['user_id'] is int
              ? json['user_id']
              : int.tryParse(json['id']?.toString() ?? json['user_id']?.toString() ?? '0') ?? 0),
      nickname: json['nickname']?.toString() ?? '',
      profilePhoto: json['profile_photo']?.toString(),
      avatarUrl: json['avatar_url'] != null && json['avatar_url'].toString().isNotEmpty
          ? ApiConfig.buildImageUrl(json['avatar_url'].toString())
          : (json['profile_photo'] != null && json['profile_photo'].toString().isNotEmpty
              ? ApiConfig.buildImageUrl(json['profile_photo'].toString())
              : null),
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nickname': nickname,
      'profile_photo': profilePhoto,
      'avatar_url': avatarUrl,
      'created_at': createdAt,
    };
  }
}

