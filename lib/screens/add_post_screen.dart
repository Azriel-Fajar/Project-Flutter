import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image/image.dart' as img; // Untuk kompresi dan crop gambar
import 'package:path_provider/path_provider.dart'; // Untuk direktori sementara

class AddPostScreen extends StatefulWidget {
  final String? postId;

  AddPostScreen({this.postId});

  @override
  _AddPostScreenState createState() => _AddPostScreenState();
}

class _AddPostScreenState extends State<AddPostScreen> {
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _imageFile;
  bool _isLoading = false;
  List<File> _galleryImages = []; // Daftar gambar dari galeri
  bool _isGalleryLoaded = false; // Status apakah galeri sudah dimuat
  double _aspectRatio = 1.0; // Default aspect ratio 1:1
  bool _isCropping = false; // Status apakah sedang dalam mode crop

  @override
  void initState() {
    super.initState();
    _loadGalleryImages(); // Muat gambar dari galeri saat screen dibuka
    if (widget.postId != null) {
      _loadPostData(widget.postId!);
    }
  }

  Future<void> _loadPostData(String postId) async {
    DocumentSnapshot postDoc =
        await FirebaseFirestore.instance.collection('posts').doc(postId).get();
    if (postDoc.exists) {
      setState(() {
        _descriptionController.text = postDoc['description'];
      });
    }
  }

  Future<void> _loadGalleryImages() async {
    try {
      final List<XFile>? images = await _picker.pickMultiImage();
      if (images != null && images.isNotEmpty) {
        setState(() {
          _galleryImages = images.map((image) => File(image.path)).toList();
          _isGalleryLoaded = true;
        });
      } else {
        // Jika tidak ada gambar yang dipilih, kembali ke halaman sebelumnya
        Navigator.of(context).pop();
      }
    } catch (e) {
      print('Error loading gallery images: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading gallery images: $e')),
      );
    }
  }

  Future<void> _pickImage(File imageFile) async {
    setState(() {
      _imageFile = imageFile;
      _isCropping = true; // Masuk ke mode crop setelah memilih gambar
    });
  }

  Future<File?> _cropAndResizeImage(File file, double aspectRatio) async {
    final tempDir = await getTemporaryDirectory();
    final path = tempDir.path;
    img.Image image = img.decodeImage(file.readAsBytesSync())!;

    // Hitung ukuran crop berdasarkan aspect ratio
    int cropWidth = image.width;
    int cropHeight = image.height;

    if (aspectRatio > 1.0) {
      // Landscape (16:9)
      cropHeight = (cropWidth / aspectRatio).round();
    } else if (aspectRatio < 1.0) {
      // Portrait (3:4)
      cropWidth = (cropHeight * aspectRatio).round();
    } else {
      // Square (1:1)
      if (image.width > image.height) {
        cropWidth = image.height;
      } else {
        cropHeight = image.width;
      }
    }

    // Crop gambar
    img.Image croppedImage = img.copyCrop(
      image,
      x: (image.width - cropWidth) ~/ 2,
      y: (image.height - cropHeight) ~/ 2,
      width: cropWidth,
      height: cropHeight,
    );

    // Simpan gambar yang sudah di-crop
    final croppedFile =
        File('$path/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg')
          ..writeAsBytesSync(img.encodeJpg(croppedImage, quality: 85));
    return croppedFile;
  }

  Future<void> _uploadPost() async {
    if (_descriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please provide a description.')),
      );
      return;
    }

    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select an image.')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('User is not logged in')),
        );
        return;
      }

      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      String profileImageUrl = userDoc['profileImage'] ?? '';
      String username = userDoc['username'] ?? 'Anonymous';

      // Crop dan resize gambar sesuai aspect ratio
      File? croppedImage = await _cropAndResizeImage(_imageFile!, _aspectRatio);

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('post_images')
          .child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await storageRef.putFile(croppedImage!);
      String imageUrl = await storageRef.getDownloadURL();

      if (widget.postId == null) {
        // New post
        await FirebaseFirestore.instance.collection('posts').add({
          'authorId': user.uid,
          'authorName': username,
          'authorProfileImage': profileImageUrl,
          'description': _descriptionController.text,
          'imageUrl': imageUrl,
          'timestamp': FieldValue.serverTimestamp(),
          'likes': [],
        });
      } else {
        // Update existing post
        await FirebaseFirestore.instance
            .collection('posts')
            .doc(widget.postId)
            .update({
          'description': _descriptionController.text,
          'imageUrl': imageUrl,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }

      Navigator.of(context).pop();
    } catch (e) {
      print('Error uploading post: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading post: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _changeAspectRatio(double ratio) {
    setState(() {
      _aspectRatio = ratio;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.postId == null ? 'Add Post' : 'Edit Post'),
        actions: [
          IconButton(
            icon: Icon(Icons.check),
            onPressed: _uploadPost,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_imageFile != null && _isCropping)
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 3.0,
                            child: AspectRatio(
                              aspectRatio: _aspectRatio,
                              child: Image.file(
                                _imageFile!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              icon: Icon(Icons.crop_square),
                              onPressed: () => _changeAspectRatio(1.0),
                              tooltip: '1:1 (Square)',
                            ),
                            IconButton(
                              icon: Icon(Icons.crop_portrait),
                              onPressed: () => _changeAspectRatio(3 / 4),
                              tooltip: '3:4 (Portrait)',
                            ),
                            IconButton(
                              icon: Icon(Icons.crop_landscape),
                              onPressed: () => _changeAspectRatio(16 / 9),
                              tooltip: '16:9 (Landscape)',
                            ),
                          ],
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _isCropping = false; // Keluar dari mode crop
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Colors.white, // Warna background putih
                            foregroundColor: Colors.black, // Warna teks hitam
                          ),
                          child: Text('Done Cropping'),
                        ),
                      ],
                    ),
                  ),
                if (_imageFile == null && _isGalleryLoaded)
                  Expanded(
                    child: GridView.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 2,
                        mainAxisSpacing: 2,
                      ),
                      itemCount: _galleryImages.length,
                      itemBuilder: (context, index) {
                        return GestureDetector(
                          onTap: () {
                            _pickImage(_galleryImages[index]);
                          },
                          child: Image.file(
                            _galleryImages[index],
                            fit: BoxFit.cover,
                          ),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: TextField(
                    controller: _descriptionController,
                    decoration: InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                ),
              ],
            ),
    );
  }
}
