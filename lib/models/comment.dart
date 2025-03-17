import 'package:cloud_firestore/cloud_firestore.dart';

class Comment {
  final String id;
  final String content;
  final String userId;
  final String username;
  final String userProfileImage;
  final DateTime timestamp;

  Comment({
    required this.id,
    required this.content,
    required this.userId,
    required this.username,
    this.userProfileImage = '',
    required this.timestamp,
  });

  factory Comment.fromJson(Map<String, dynamic> json, String id) {
    return Comment(
      id: id,
      content: json['text'] ?? '',
      userId: json['userId'] ?? '',
      username: json['username'] ?? 'Anonymous',
      userProfileImage: json['userProfileImage'] ?? '',
      timestamp: json['timestamp'] != null
          ? (json['timestamp'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
}