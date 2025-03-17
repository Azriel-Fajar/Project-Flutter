import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'post_detail_screen.dart'; // Import PostDetailScreen

class FavoritesScreen extends StatefulWidget {
  @override
  _FavoritesScreenState createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  User? user;
  List<QueryDocumentSnapshot> _favoritePosts = [];
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    user = FirebaseAuth.instance.currentUser;
    _loadFavoritePosts();
  }

  Future<void> _loadFavoritePosts() async {
    if (user != null) {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();
      final favoritePostIds = List<String>.from(userDoc['favorites'] ?? []);
      if (favoritePostIds.isNotEmpty) {
        final favoritePosts = await FirebaseFirestore.instance
            .collection('posts')
            .where(FieldPath.documentId, whereIn: favoritePostIds)
            .get();
        setState(() {
          _favoritePosts = favoritePosts.docs;
        });
      } else {
        setState(() {
          _favoritePosts = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Favorite Posts'),
      ),
      body: _favoritePosts.isEmpty
          ? Center(child: Text('No favorite posts'))
          : PageView.builder(
              controller: _pageController,
              itemCount: _favoritePosts.length,
              itemBuilder: (context, index) {
                final post = _favoritePosts[index];
                final data = post.data() as Map<String, dynamic>;
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PostDetailScreen(
                          authorId: data['authorId'], // Pass the authorId
                          posts: _favoritePosts,
                          initialIndex: index, postId: '',
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Card(
                      elevation: 5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(15),
                              ),
                              child: CachedNetworkImage(
                                imageUrl: data['imageUrl'],
                                fit: BoxFit.cover,
                                placeholder: (context, url) =>
                                    Center(child: CircularProgressIndicator()),
                                errorWidget: (context, url, error) =>
                                    Icon(Icons.image_not_supported),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              data['description'] ?? 'No description',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}