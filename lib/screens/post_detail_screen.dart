import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../models/comment.dart';

class PostDetailScreen extends StatefulWidget {
  final String postId;
  final String authorId;
  final List<QueryDocumentSnapshot<Object?>> posts;
  final int initialIndex;

  PostDetailScreen({
    required this.postId,
    required this.authorId,
    required this.posts,
    required this.initialIndex,
  });

  @override
  _PostDetailScreenState createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late User? _user;
  Map<String, TextEditingController> _commentControllers = {};
  Map<String, FocusNode> _commentFocusNodes = {};
  Map<String, bool> _hideLikeCount = {};
  Map<String, bool> _hideFavoriteCount = {};

  @override
  void initState() {
    super.initState();
    _user = _auth.currentUser;
  }

  @override
  void dispose() {
    _commentControllers.forEach((key, controller) => controller.dispose());
    _commentFocusNodes.forEach((key, focusNode) => focusNode.dispose());
    super.dispose();
  }

  Future<void> _toggleLike(String postId, bool isLiked) async {
    final userId = _user?.uid;
    if (userId != null) {
      final postRef = _firestore.collection('posts').doc(postId);
      if (isLiked) {
        await postRef.update({
          'likes': FieldValue.arrayRemove([userId])
        });
      } else {
        await postRef.update({
          'likes': FieldValue.arrayUnion([userId])
        });
      }
    }
  }

  Future<void> _toggleFavorite(String postId, bool isFavorited) async {
    final userId = _user?.uid;
    if (userId != null) {
      final userRef = _firestore.collection('users').doc(userId);
      if (isFavorited) {
        await userRef.update({
          'favorites': FieldValue.arrayRemove([postId])
        });
      } else {
        await userRef.update({
          'favorites': FieldValue.arrayUnion([postId])
        });
      }
    }
  }

  Future<void> _addComment(String postId, String text) async {
    if (text.trim().isEmpty || _user == null) return;

    try {
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(_user!.uid).get();
      String profileImageUrl = userDoc['profileImage'] ?? '';
      String username = userDoc['username'] ?? 'Anonymous';

      await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .add({
        'text': text,
        'userId': _user!.uid,
        'username': username,
        'userProfileImage': profileImageUrl,
        'timestamp': FieldValue.serverTimestamp(),
      });
      _commentControllers[postId]?.clear();
      _commentFocusNodes[postId]?.unfocus();
    } catch (e) {
      print('Error adding comment: $e');
    }
  }

  Widget _buildCommentInput(String postId, Function(bool) onFocusChange) {
    if (!_commentControllers.containsKey(postId)) {
      _commentControllers[postId] = TextEditingController();
    }
    if (!_commentFocusNodes.containsKey(postId)) {
      _commentFocusNodes[postId] = FocusNode();
    }

    _commentFocusNodes[postId]!.addListener(() {
      onFocusChange(_commentFocusNodes[postId]!.hasFocus);
    });

    return Container(
      height: 60,
      margin: EdgeInsets.only(
        bottom: 16.0,
        left: 16.0,
        right: 16.0,
      ),
      color: Colors.transparent,
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 8.0,
      ),
      child: Material(
        color: Colors.transparent,
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[800],
                shape: BoxShape.circle,
              ),
              child: FutureBuilder<DocumentSnapshot>(
                future: _firestore.collection('users').doc(_user?.uid).get(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.transparent,
                      child: Icon(Icons.person, color: Colors.white),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.transparent,
                      child: Icon(Icons.person, color: Colors.white),
                    );
                  }
                  final userData =
                      snapshot.data!.data() as Map<String, dynamic>;
                  final profileImageUrl = userData['profileImage'] ?? '';
                  return CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.transparent,
                    backgroundImage: profileImageUrl.isNotEmpty
                        ? CachedNetworkImageProvider(profileImageUrl)
                        : null,
                    child: profileImageUrl.isEmpty
                        ? Icon(Icons.person, color: Colors.white)
                        : null,
                  );
                },
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: TextField(
                  controller: _commentControllers[postId],
                  focusNode: _commentFocusNodes[postId],
                  decoration: InputDecoration(
                    hintText: 'Add a comment...',
                    hintStyle: TextStyle(color: Colors.white70),
                    border: InputBorder.none,
                  ),
                  style: TextStyle(color: Colors.white),
                  onSubmitted: (value) {
                    if (value.isNotEmpty) {
                      _addComment(postId, value);
                      _commentControllers[postId]?.clear();
                      _commentFocusNodes[postId]?.unfocus();
                    }
                  },
                ),
              ),
            ),
            SizedBox(width: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[800],
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(Icons.send, color: Colors.white),
                onPressed: () {
                  if (_commentControllers[postId]?.text.isNotEmpty ?? false) {
                    _addComment(postId, _commentControllers[postId]!.text);
                    _commentControllers[postId]?.clear();
                    _commentFocusNodes[postId]?.unfocus();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsList(String postId, String authorId) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.docs.isEmpty) {
          return Center(
              child: Text('No comments yet',
                  style: TextStyle(color: Colors.white)));
        }
        final comments = snapshot.data!.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return Comment.fromJson(data, doc.id);
        }).toList();

        return ListView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          itemCount: comments.length,
          itemBuilder: (context, index) {
            final comment = comments[index];
            return GestureDetector(
              onLongPress: () {
                _showDeleteCommentDialog(context, postId, comment.id);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundImage: comment.userProfileImage.isNotEmpty
                          ? CachedNetworkImageProvider(comment.userProfileImage)
                          : null,
                      child: comment.userProfileImage.isEmpty
                          ? Icon(Icons.person)
                          : null,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            comment.username,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.white),
                          ),
                          Text(comment.content,
                              style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDeleteCommentDialog(
      BuildContext context, String postId, String commentId) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text("Delete Comment"),
          content: Text("Are you sure you want to delete this comment?"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text("Cancel", style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: () async {
                await _deleteComment(postId, commentId);
                Navigator.of(context).pop();
              },
              child: Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteComment(String postId, String commentId) async {
    try {
      await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .doc(commentId)
          .delete();
      print('Comment deleted successfully');
    } catch (e) {
      print('Error deleting comment: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting comment: $e')),
      );
    }
  }

  void _showComments(BuildContext context, String postId, String authorId) {
    bool isInputFocused = false;
    ScrollController scrollController = ScrollController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return GestureDetector(
          onTap: () {
            Navigator.of(context).pop();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: GestureDetector(
              onTap: () {
                FocusScope.of(context).unfocus();
              },
              child: DraggableScrollableSheet(
                initialChildSize: 0.5,
                minChildSize: 0.25,
                maxChildSize: 0.75,
                snap: true,
                snapSizes: [0.5],
                builder: (context, scrollController) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 16.0),
                    child: Column(
                      children: [
                        Container(
                          height: 48,
                          alignment: Alignment.center,
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey[600],
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: scrollController,
                            child: _buildCommentsList(postId, authorId),
                          ),
                        ),
                        _buildCommentInput(postId, (hasFocus) {
                          isInputFocused = hasFocus;
                          if (hasFocus) {
                            scrollController.animateTo(
                              scrollController.position.maxScrollExtent,
                              duration: Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                            );
                          }
                        }),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    ).then((_) {
      FocusScope.of(context).requestFocus(_commentFocusNodes[postId]);
    });
  }

  String _getTimeAgo(Timestamp timestamp) {
    final now = DateTime.now();
    final postTime = timestamp.toDate();
    final difference = now.difference(postTime);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'Just now';
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.posts[widget.initialIndex];
    final data = post.data() as Map<String, dynamic>;
    final postId = post.id;

    final authorId = data['authorId'];
    final authorName = data['authorName'];
    final imageUrl = data['imageUrl'];
    final description = data['description'];
    final authorProfileImage = data['authorProfileImage'];
    final likes = data['likes'] ?? [];
    final favorites = data['favorites'] ?? [];
    final isLiked = likes.contains(_user?.uid);
    final isFavorited = favorites.contains(_user?.uid);
    final timestamp = data['timestamp'] ?? Timestamp.now();
    final timeAgo = _getTimeAgo(timestamp);

    return Scaffold(
      appBar: AppBar(
        title: Text('Post Detail'),
        backgroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundImage: authorProfileImage.isNotEmpty
                        ? CachedNetworkImageProvider(authorProfileImage)
                        : null,
                    child:
                        authorProfileImage.isEmpty ? Icon(Icons.person) : null,
                  ),
                  SizedBox(width: 10),
                  Text(
                    authorName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            if (imageUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (context, url) => Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: Container(
                    color: Colors.white,
                  ),
                ),
                errorWidget: (context, url, error) => Icon(
                  Icons.image_not_supported,
                  color: Colors.white,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                children: [
                  // Tombol Like
                  IconButton(
                    icon:
                        Icon(isLiked ? Icons.favorite : Icons.favorite_border),
                    color: isLiked ? Colors.red : Colors.white,
                    onPressed: () {
                      _toggleLike(postId, isLiked);
                    },
                  ),
                  // Jumlah Like
                  Text(
                    likes.length.toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 8), // Jarak antara like dan favorite
                  // Tombol Favorite
                  IconButton(
                    icon: Icon(
                        isFavorited ? Icons.bookmark : Icons.bookmark_border),
                    color: Colors.white,
                    onPressed: () {
                      _toggleFavorite(postId, isFavorited);
                    },
                  ),
                  // Jumlah Favorite
                  Text(
                    favorites.length.toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 8), // Jarak antara favorite dan komentar
                  // Tombol Komentar
                  IconButton(
                    icon: Icon(Icons.comment),
                    color: Colors.white,
                    onPressed: () {
                      _showComments(context, postId, authorId);
                    },
                  ),
                  // Jumlah Komentar
                  StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection('posts')
                        .doc(postId)
                        .collection('comments')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return Text(
                          '0',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }
                      return Text(
                        snapshot.data!.docs.length.toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: TextStyle(color: Colors.white),
                  ),
                  SizedBox(height: 4),
                  Text(
                    timeAgo,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
