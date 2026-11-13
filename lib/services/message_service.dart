import '../config/api_config.dart';
import '../models/blocked_user.dart';
import '../models/message.dart';
import 'api_service.dart';

class MessageService {
  static Future<List<ConversationThread>> getThreads() async {
    final res = await ApiService.get(ApiConfig.messageThreads);
    if (res is Map<String, dynamic> && res['threads'] is List) {
      return (res['threads'] as List)
          .map((t) => ConversationThread.fromJson(t as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<Map<String, dynamic>> getThreadData(int otherUserId) async {
    final res = await ApiService.get('${ApiConfig.messageThread}/$otherUserId');
    if (res is Map<String, dynamic>) {
      final messages = (res['messages'] as List? ?? [])
          .map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
          .toList();
      final other = res['other_user'] as Map<String, dynamic>?;
      return {
        'messages': messages,
        'is_deleted': other?['is_deleted'] == true,
        'other_nickname': other?['nickname']?.toString() ?? '',
        'is_blocked_by_me': other?['is_blocked_by_me'] == true,
        'is_blocked_by_other': other?['is_blocked_by_other'] == true,
        'can_block': other?['can_block'] == true,
        'is_support': other?['is_support'] == true,
      };
    }
    return {
      'messages': <ChatMessage>[],
      'is_deleted': false,
      'other_nickname': '',
      'is_blocked_by_me': false,
      'is_blocked_by_other': false,
      'can_block': false,
      'is_support': false,
    };
  }

  static Future<Map<String, dynamic>?> getSupportInfo() async {
    try {
      final res = await ApiService.get(ApiConfig.messageSupport);
      if (res is Map<String, dynamic> && res['admin_user'] is Map<String, dynamic>) {
        return res['admin_user'] as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<List<ChatMessage>> getThreadMessages(int otherUserId) async {
    final data = await getThreadData(otherUserId);
    return data['messages'] as List<ChatMessage>;
  }

  static Future<ChatMessage> sendMessage({
    required int receiverId,
    required String message,
    int? imageId,
    String? captchaToken,
    String? captcha,
  }) async {
    final body = <String, dynamic>{
      'receiver_id': receiverId,
      'message': message.trim(),
    };
    if (imageId != null && imageId > 0) {
      body['image_id'] = imageId;
    }
    if (captchaToken != null && captchaToken.isNotEmpty) {
      body['captcha_token'] = captchaToken;
    }
    if (captcha != null && captcha.isNotEmpty) {
      body['captcha'] = captcha.trim();
    }

    final res = await ApiService.post(ApiConfig.messageSend, body: body);
    return ChatMessage.fromJson(res as Map<String, dynamic>);
  }

  static Future<int> getUnreadCount() async {
    try {
      final res = await ApiService.get(ApiConfig.unreadCount);
      if (res is Map<String, dynamic> && res['unread_count'] is int) {
        return res['unread_count'];
      }
    } catch (_) {}
    return 0;
  }

  static Future<bool> deleteMessage(int messageId) async {
    final res = await ApiService.delete('/messages/$messageId');
    return res != null;
  }

  static Future<bool> clearThread(int otherUserId) async {
    final res = await ApiService.delete('/messages/threads/$otherUserId');
    return res != null;
  }
  static Future<bool> blockUser(int otherUserId) async {
    final res = await ApiService.post('/messages/user/$otherUserId/block');
    return res != null;
  }

  static Future<bool> blockUserByNickname(String nickname) async {
    final res = await ApiService.post('/users/block', body: {'nickname': nickname.trim()});
    return res != null;
  }

  static Future<List<BlockedUser>> getBlockedUsers() async {
    final res = await ApiService.get('/users/blocked');
    if (res is Map<String, dynamic> && res['users'] is List) {
      return (res['users'] as List)
          .map((u) => BlockedUser.fromJson(u as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<bool> unblockUser(int otherUserId) async {
    final res = await ApiService.post('/messages/user/$otherUserId/unblock');
    return res != null;
  }
}
