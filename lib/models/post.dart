class Post {
  final int id;
  final String content;
  final List<String> likedBy;
  final List<String> favoritedBy;

  Post({
    required this.id,
    required this.content,
    required this.likedBy,
    required this.favoritedBy,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'],
      content: json['content'],
      likedBy: List<String>.from(json['likedBy'] ?? []),
      favoritedBy: List<String>.from(json['favoritedBy'] ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'likedBy': likedBy,
      'favoritedBy': favoritedBy,
    };
  }
}
