import '../config/api_config.dart';

class MessageAttachment {
  final int itemId;
  final String title;
  final String? imageUrl;
  final String superitem;

  MessageAttachment({
    required this.itemId,
    required this.title,
    this.imageUrl,
    this.superitem = 'car',
  });

  factory MessageAttachment.fromJson(Map<String, dynamic> json) {
    final rawId = json['item_id'];
    return MessageAttachment(
      itemId: rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '0') ?? 0,
      title: json['title'] ?? '',
      imageUrl: json['image_url'] != null ? ApiConfig.buildImageUrl(json['image_url']) : null,
      superitem: json['superitem'] ?? 'car',
    );
  }
}

class ChatMessage {
  final int id;
  final int senderId;
  final int receiverId;
  final bool isOutgoing;
  final bool canRecall;
  final bool canDelete;
  final String message;
  final MessageAttachment? attachment;
  final bool isRead;
  final String createdAt;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.isOutgoing,
    this.canRecall = false,
    this.canDelete = false,
    required this.message,
    this.attachment,
    required this.isRead,
    required this.createdAt,
  });

  bool get isRecallable {
    if (canDelete) return true;
    if (canRecall) return true;
    if (!isOutgoing) return false;
    try {
      final dt = DateTime.parse(createdAt);
      return DateTime.now().difference(dt).inSeconds <= 120;
    } catch (_) {
      return false;
    }
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      senderId: json['sender_id'] is int ? json['sender_id'] : int.tryParse(json['sender_id'].toString()) ?? 0,
      receiverId: json['receiver_id'] is int ? json['receiver_id'] : int.tryParse(json['receiver_id'].toString()) ?? 0,
      isOutgoing: json['is_outgoing'] == true,
      canRecall: json['can_recall'] == true || json['can_delete'] == true,
      canDelete: json['can_delete'] == true,
      message: json['message'] ?? '',
      attachment: json['attachment'] != null ? MessageAttachment.fromJson(json['attachment']) : null,
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] ?? '',
    );
  }
}

class ConversationThread {
  final int otherUserId;
  final String otherNickname;
  final String? avatarUrl;
  final String otherBio;
  final bool isDeleted;
  final String lastMessage;
  final String lastMessageTime;
  final int lastSenderId;
  final int unreadCount;

  ConversationThread({
    required this.otherUserId,
    required this.otherNickname,
    this.avatarUrl,
    required this.otherBio,
    this.isDeleted = false,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.lastSenderId,
    required this.unreadCount,
  });

  factory ConversationThread.fromJson(Map<String, dynamic> json) {
    final other = json['other_user'] ?? {};
    final rawAvatar = other['avatar_url']?.toString();
    return ConversationThread(
      otherUserId: other['id'] is int ? other['id'] : int.tryParse(other['id'].toString()) ?? 0,
      otherNickname: other['nickname'] ?? 'User',
      avatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? ApiConfig.buildImageUrl(rawAvatar) : null,
      otherBio: other['bio'] ?? '',
      isDeleted: other['is_deleted'] == true,
      lastMessage: json['last_message'] ?? '',
      lastMessageTime: json['last_message_time'] ?? '',
      lastSenderId: json['last_sender_id'] is int ? json['last_sender_id'] : 0,
      unreadCount: json['unread_count'] is int ? json['unread_count'] : 0,
    );
  }
}
