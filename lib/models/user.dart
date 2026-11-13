import '../config/api_config.dart';
import 'package:flutter/widgets.dart';
import 'country.dart';

class User {
  final int id;
  final String nickname;
  final String bio;
  final String country;
  final String state;
  final String region;
  final String postcode;
  final String? profilePhoto;
  final String? avatarUrl;
  final String theme;
  final String language;
  final bool isAdmin;
  final bool twoFactorEnabled;
  final int unreadMessages;
  final int totalItems;
  final int publishedItems;
  final int blockedUsersCount;
  final int watchlistCount;
  final int watchlistLimit;
  final int? uploadLimit;
  final int uploadCount;
  final int? remainingUploads;
  final bool isUnlimitedUploads;
  final bool canUpload;

  User({
    required this.id,
    required this.nickname,
    this.bio = '',
    this.country = '',
    this.state = '',
    this.region = '',
    this.postcode = '',
    this.profilePhoto,
    this.avatarUrl,
    this.theme = 'light',
    this.language = 'en',
    this.isAdmin = false,
    this.twoFactorEnabled = false,
    this.unreadMessages = 0,
    int? totalItems,
    this.publishedItems = 0,
    this.blockedUsersCount = 0,
    this.watchlistCount = 0,
    this.watchlistLimit = 10,
    this.uploadLimit,
    this.uploadCount = 0,
    this.remainingUploads,
    this.isUnlimitedUploads = false,
    this.canUpload = true,
  }) : totalItems = totalItems ?? 0;

  factory User.fromJson(Map<String, dynamic> json) {
    final quota = json['quota'] is Map<String, dynamic>
        ? json['quota'] as Map<String, dynamic>
        : (json['stats']?['quota'] is Map<String, dynamic>
            ? json['stats']['quota'] as Map<String, dynamic>
            : null);

    final totalItems = json['total_items'] is int
        ? json['total_items'] as int
        : (json['stats']?['total_items'] is int
            ? json['stats']['total_items'] as int
            : 0);

    final isAdmin = json['is_admin'] == true || json['is_admin'] == 1;

    int? limit;
    if (quota != null && quota['limit'] is int) {
      limit = quota['limit'];
    } else if (json['upload_limit'] is int) {
      limit = json['upload_limit'];
    }

    final currentUploads = quota != null && quota['current'] is int
        ? quota['current'] as int
        : totalItems;

    final publishedItems = json['published_items'] is int
        ? json['published_items'] as int
        : (json['stats']?['published_items'] is int
            ? json['stats']['published_items'] as int
            : (quota != null && quota['published'] is int ? quota['published'] as int : currentUploads));

    final blockedUsersCount = json['blocked_users_count'] is int
        ? json['blocked_users_count'] as int
        : (json['stats']?['blocked_users_count'] is int
            ? json['stats']['blocked_users_count'] as int
            : 0);

    final watchlistCount = json['watchlist_count'] is int
        ? json['watchlist_count'] as int
        : (json['stats']?['watchlist_count'] is int
            ? json['stats']['watchlist_count'] as int
            : 0);

    final watchlistLimit = json['watchlist_limit'] is int
        ? json['watchlist_limit'] as int
        : (json['stats']?['watchlist_limit'] is int
            ? json['stats']['watchlist_limit'] as int
            : 10);

    int? remaining;
    if (quota != null && quota['remaining'] is int) {
      remaining = quota['remaining'];
    } else if (limit != null) {
      remaining = limit > currentUploads ? limit - currentUploads : 0;
    }

    final isUnlimited = quota != null && quota['is_unlimited'] == true
        ? true
        : (isAdmin || limit == 0);

    final allowed = quota != null && quota['allowed'] != null
        ? quota['allowed'] == true
        : (isUnlimited || (limit == null || currentUploads < limit));

    return User(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      nickname: json['nickname'] ?? '',
      bio: json['bio'] ?? '',
      country: json['country'] ?? '',
      state: json['state'] ?? '',
      region: json['region'] ?? '',
      postcode: json['postcode'] ?? '',
      profilePhoto: json['profile_photo'],
      avatarUrl: json['avatar_url'] != null
          ? ApiConfig.buildImageUrl(json['avatar_url'])
          : (json['profile_photo'] != null ? ApiConfig.buildImageUrl(json['profile_photo']) : null),
      theme: json['theme'] ?? 'light',
      language: json['language'] ?? 'en',
      isAdmin: isAdmin,
      twoFactorEnabled: json['two_factor_enabled'] == true || json['two_factor_enabled'] == 1,
      unreadMessages: json['unread_messages'] is int
          ? json['unread_messages']
          : (json['stats']?['unread_messages'] ?? 0),
      totalItems: totalItems,
      publishedItems: publishedItems,
      blockedUsersCount: blockedUsersCount,
      watchlistCount: watchlistCount,
      watchlistLimit: watchlistLimit,
      uploadLimit: limit,
      uploadCount: currentUploads,
      remainingUploads: remaining,
      isUnlimitedUploads: isUnlimited,
      canUpload: allowed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nickname': nickname,
      'bio': bio,
      'country': country,
      'state': state,
      'region': region,
      'postcode': postcode,
      'profile_photo': profilePhoto,
      'avatar_url': avatarUrl,
      'theme': theme,
      'language': language,
      'is_admin': isAdmin,
      'two_factor_enabled': twoFactorEnabled,
      'unread_messages': unreadMessages,
      'total_items': totalItems,
      'published_items': publishedItems,
      'blocked_users_count': blockedUsersCount,
      'watchlist_count': watchlistCount,
      'watchlist_limit': watchlistLimit,
    };
  }

  String get locationString {
    final opt = CountryOption.find(country);
    final countryLabel = opt != null ? '${opt.flag} ${opt.name}' : country.trim();
    final pCode = postcode.trim();
    if (countryLabel.isNotEmpty && pCode.isNotEmpty) {
      return '$countryLabel · $pCode';
    }
    return countryLabel.isNotEmpty ? countryLabel : pCode;
  }

  String localizedLocationString(BuildContext context) {
    final opt = CountryOption.find(country);
    final countryLabel = opt != null ? '${opt.flag} ${opt.localizedName(context)}' : country.trim();
    final pCode = postcode.trim();
    if (countryLabel.isNotEmpty && pCode.isNotEmpty) {
      return '$countryLabel · $pCode';
    }
    return countryLabel.isNotEmpty ? countryLabel : pCode;
  }

  User copyWith({
    int? id,
    String? nickname,
    String? bio,
    String? country,
    String? state,
    String? region,
    String? postcode,
    String? profilePhoto,
    String? avatarUrl,
    String? theme,
    String? language,
    bool? isAdmin,
    bool? twoFactorEnabled,
    int? unreadMessages,
    int? totalItems,
    int? publishedItems,
    int? blockedUsersCount,
    int? watchlistCount,
    int? watchlistLimit,
    int? uploadLimit,
    int? uploadCount,
    int? remainingUploads,
    bool? isUnlimitedUploads,
    bool? canUpload,
  }) {
    return User(
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      bio: bio ?? this.bio,
      country: country ?? this.country,
      state: state ?? this.state,
      region: region ?? this.region,
      postcode: postcode ?? this.postcode,
      profilePhoto: profilePhoto ?? this.profilePhoto,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      theme: theme ?? this.theme,
      language: language ?? this.language,
      isAdmin: isAdmin ?? this.isAdmin,
      twoFactorEnabled: twoFactorEnabled ?? this.twoFactorEnabled,
      unreadMessages: unreadMessages ?? this.unreadMessages,
      totalItems: totalItems ?? this.totalItems,
      publishedItems: publishedItems ?? this.publishedItems,
      blockedUsersCount: blockedUsersCount ?? this.blockedUsersCount,
      watchlistCount: watchlistCount ?? this.watchlistCount,
      watchlistLimit: watchlistLimit ?? this.watchlistLimit,
      uploadLimit: uploadLimit ?? this.uploadLimit,
      uploadCount: uploadCount ?? this.uploadCount,
      remainingUploads: remainingUploads ?? this.remainingUploads,
      isUnlimitedUploads: isUnlimitedUploads ?? this.isUnlimitedUploads,
      canUpload: canUpload ?? this.canUpload,
    );
  }
}
