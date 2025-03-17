import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'add_post_screen.dart';
import 'profile_screen.dart';
import 'user_profile_screen.dart';
import '../models/comment.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  User? user;
  List<QueryDocumentSnapshot<Object?>> _posts = [];
  Map<String, TextEditingController> _commentControllers = {};
  Map<String, FocusNode> _commentFocusNodes = {};
  Map<String, bool> _hideLikeCount = {};
  Map<String, bool> _hideFavoriteCount = {};

  @override
  void initState() {
    super.initState();
    user = FirebaseAuth.instance.currentUser;
  }

  @override
  void dispose() {
    _commentControllers.forEach((key, controller) => controller.dispose());
    _commentFocusNodes.forEach((key, focusNode) => focusNode.dispose());
    super.dispose();
  }

  Future<void> _deletePost(String postId) async {
    try {
      await FirebaseFirestore.instance.collection('posts').doc(postId).delete();
      print('Post deleted successfully');
    } catch (e) {
      print('Error deleting post: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting post: $e')),
      );
    }
  }

  Future<void> _deleteComment(String postId, String commentId) async {
    try {
      print('Deleting comment with ID: $commentId from post: $postId');
      await FirebaseFirestore.instance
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

  Future<void> _toggleLike(String postId, bool isLiked) async {
    final userId = user?.uid;
    if (userId != null) {
      final postRef =
          FirebaseFirestore.instance.collection('posts').doc(postId);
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
    final userId = user?.uid;
    if (userId != null) {
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(userId);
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
    if (text.trim().isEmpty || user == null) return;

    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();
      String profileImageUrl = userDoc['profileImage'] ?? '';
      String username = userDoc['username'] ?? 'Anonymous';

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .add({
        'text': text,
        'userId': user!.uid,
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
      height: 60, // Tinggi tetap untuk container input komentar
      margin: EdgeInsets.only(
        bottom: 16.0, // Margin bawah untuk menghindari mepet ke layar
        left: 16.0,
        right: 16.0,
      ),
      color: Colors.transparent, // Background transparan untuk container utama
      padding: EdgeInsets.only(
        bottom:
            MediaQuery.of(context).viewInsets.bottom, // Padding untuk keyboard
        top: 8.0,
      ),
      child: Material(
        color:
            Colors.transparent, // Background transparan untuk Material widget
        child: Row(
          children: [
            // Foto profil pengguna dengan background color
            Container(
              decoration: BoxDecoration(
                color:
                    Colors.grey[800], // Background color untuk profile picture
                shape: BoxShape.circle, // Bentuk lingkaran
              ),
              child: FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(user?.uid)
                    .get(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return CircleAvatar(
                      radius: 16,
                      backgroundColor:
                          Colors.transparent, // Background transparan
                      child: Icon(Icons.person, color: Colors.white),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return CircleAvatar(
                      radius: 16,
                      backgroundColor:
                          Colors.transparent, // Background transparan
                      child: Icon(Icons.person, color: Colors.white),
                    );
                  }
                  final userData =
                      snapshot.data!.data() as Map<String, dynamic>;
                  final profileImageUrl = userData['profileImage'] ?? '';
                  return CircleAvatar(
                    radius: 20,
                    backgroundColor:
                        Colors.transparent, // Background transparan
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
            // Input komentar dengan background color
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[800], // Background color untuk input
                  borderRadius: BorderRadius.circular(20), // Border radius
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: TextField(
                  controller: _commentControllers[postId],
                  focusNode: _commentFocusNodes[postId],
                  decoration: InputDecoration(
                    hintText: 'Add a comment...',
                    hintStyle:
                        TextStyle(color: Colors.white70), // Warna hint text
                    border: InputBorder.none, // Hapus border
                  ),
                  style: TextStyle(color: Colors.white), // Warna text input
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
            // Tombol kirim dengan background color
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[800], // Background color untuk tombol kirim
                shape: BoxShape.circle, // Bentuk lingkaran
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
      stream: FirebaseFirestore.instance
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
                // Tampilkan alert dialog untuk menghapus komentar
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
                Navigator.of(context).pop(); // Tutup dialog
              },
              child: Text("Cancel", style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: () async {
                await _deleteComment(postId, commentId); // Hapus komentar
                Navigator.of(context).pop(); // Tutup dialog
              },
              child: Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void _showPostOptions(BuildContext context, String postId) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: Icon(Icons.visibility_off),
                title: Text(_hideLikeCount[postId] == true
                    ? 'Show Like Count'
                    : 'Hide Like Count'),
                onTap: () {
                  setState(() {
                    _hideLikeCount[postId] = !(_hideLikeCount[postId] ?? false);
                  });
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.visibility_off),
                title: Text(_hideFavoriteCount[postId] == true
                    ? 'Show Favorite Count'
                    : 'Hide Favorite Count'),
                onTap: () {
                  setState(() {
                    _hideFavoriteCount[postId] =
                        !(_hideFavoriteCount[postId] ?? false);
                  });
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.edit),
                title: Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => AddPostScreen()),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.delete, color: Colors.red),
                title: Text('Delete'),
                onTap: () {
                  Navigator.pop(context);
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return AlertDialog(
                        title: Text("Confirm Delete"),
                        content:
                            Text("Are you sure you want to delete this post?"),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                            },
                            child: Text("Cancel"),
                          ),
                          TextButton(
                            onPressed: () async {
                              await _deletePost(postId);
                              Navigator.of(context).pop();
                            },
                            child: Text("Delete"),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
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
                initialChildSize: 0.5, // Tinggi default (50% layar)
                minChildSize: 0.25, // Tinggi minimal (25% layar)
                maxChildSize: 0.75, // Tinggi maksimal (75% layar)
                snap: true,
                snapSizes: [0.5], // Posisi default saat snap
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
                            // Saat input aktif, geser ke bawah untuk memastikan input terlihat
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

  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 100,
                      height: 16,
                      color: Colors.white,
                    ),
                    SizedBox(height: 4),
                    Container(
                      width: 150,
                      height: 14,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 200,
            color: Colors.white,
          ),
          SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 16,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  @override
Widget build(BuildContext context) {
  return Scaffold(
    resizeToAvoidBottomInset: true,
    appBar: AppBar(
      backgroundColor: Colors.black,
      elevation: 0,
      title: Text(
        "GalleryNest",
        style: TextStyle(
          fontWeight: FontWeight.bold, // Membuat judul menjadi bold
        ),
      ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => AddPostScreen()),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.person, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              itemCount: 3,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: _buildShimmerLoading(),
                );
              },
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(child: Text('No posts available'));
          }

          _posts = snapshot.data!.docs;

          return ListView.builder(
            cacheExtent: 1000, // Menambahkan cacheExtent untuk menghindari jump
            itemCount: _posts.length,
            itemBuilder: (context, index) {
              final doc = _posts[index];
              final data = doc.data() as Map<String, dynamic>;
              final postId = doc.id;

              String authorId = data['authorId'] ?? '';
              String authorName = data['authorName'] ?? 'Anonymous';
              String imageUrl = data['imageUrl'] ?? '';
              String description = data['description'] ?? 'No description';
              String authorProfileImage = data['authorProfileImage'] ?? '';
              List<dynamic> likes = data['likes'] ?? [];
              List<dynamic> favorites = data['favorites'] ?? [];
              bool isLiked = likes.contains(user?.uid);
              bool isFavorited = favorites.contains(user?.uid);
              Timestamp timestamp = data['timestamp'] ?? Timestamp.now();
              String timeAgo = _getTimeAgo(timestamp);

              return Card(
                color: Colors.black,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      UserProfileScreen(userId: authorId),
                                ),
                              );
                            },
                            child: CircleAvatar(
                              radius: 20,
                              backgroundImage: authorProfileImage.isNotEmpty
                                  ? CachedNetworkImageProvider(
                                      authorProfileImage)
                                  : null,
                              child: authorProfileImage.isEmpty
                                  ? Icon(Icons.person)
                                  : null,
                            ),
                          ),
                          SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      UserProfileScreen(userId: authorId),
                                ),
                              );
                            },
                            child: Text(
                              authorName,
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white),
                            ),
                          ),
                          Spacer(),
                          if (data['authorId'] == user?.uid)
                            IconButton(
                              icon: Icon(Icons.more_vert, color: Colors.white),
                              onPressed: () {
                                _showPostOptions(context, postId);
                              },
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
                          StatefulBuilder(
                            builder: (context, setState) {
                              return Row(
                                children: [
                                  IconButton(
                                    icon: Icon(isLiked
                                        ? Icons.favorite
                                        : Icons.favorite_border),
                                    color: isLiked ? Colors.red : Colors.white,
                                    onPressed: () async {
                                      await _toggleLike(postId, isLiked);
                                      setState(() {
                                        isLiked = !isLiked;
                                        if (isLiked) {
                                          likes.add(user?.uid);
                                        } else {
                                          likes.remove(user?.uid);
                                        }
                                      });
                                    },
                                  ),
                                  if (!(_hideLikeCount[postId] ?? false))
                                    Transform.translate(
                                      offset: Offset(-8, 0),
                                      child: Text(
                                        likes.length.toString(),
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          StatefulBuilder(
                            builder: (context, setState) {
                              return Row(
                                children: [
                                  IconButton(
                                    icon: Icon(isFavorited
                                        ? Icons.bookmark
                                        : Icons.bookmark_border),
                                    color: Colors.white,
                                    onPressed: () async {
                                      await _toggleFavorite(
                                          postId, isFavorited);
                                      setState(() {
                                        isFavorited = !isFavorited;
                                        if (isFavorited) {
                                          favorites.add(user?.uid);
                                        } else {
                                          favorites.remove(user?.uid);
                                        }
                                      });
                                    },
                                  ),
                                  if (!(_hideFavoriteCount[postId] ?? false))
                                    Transform.translate(
                                      offset: Offset(-8, 0),
                                      child: Text(
                                        favorites.length.toString(),
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          StreamBuilder<QuerySnapshot>(
                            stream: FirebaseFirestore.instance
                                .collection('posts')
                                .doc(postId)
                                .collection('comments')
                                .snapshots(),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData) {
                                return IconButton(
                                  icon:
                                      Icon(Icons.comment, color: Colors.white),
                                  onPressed: () {},
                                );
                              }
                              int commentCount = snapshot.data!.docs.length;
                              return Row(
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.comment,
                                        color: Colors.white),
                                    onPressed: () {
                                      _showComments(context, postId, authorId);
                                    },
                                  ),
                                  Transform.translate(
                                    offset: Offset(-8, 0),
                                    child: Text(
                                      commentCount.toString(),
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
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
              );
            },
          );
        },
      ),
    );
  }
}
