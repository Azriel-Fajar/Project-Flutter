import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/add_post_screen.dart';
import 'screens/liked_photos_screen.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kunci orientasi layar ke portrait (vertikal)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp, // Hanya izinkan orientasi portrait
    DeviceOrientation.portraitDown,
  ]);

  try {
    await Firebase.initializeApp(); // Inisialisasi Firebase
    // await FirebaseAppCheck.instance.activate(); // Opsional: Aktifkan Firebase App Check
  } catch (e) {
    print("Firebase initialization error: $e");
    // Tampilkan pesan error atau halaman error jika diperlukan
  }

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GalleryNest',
      theme: ThemeData.dark(), // Tema dark mode
      home: SplashWrapper(), // Gunakan SplashWrapper sebagai halaman awal
      routes: {
        '/login': (context) => LoginScreen(),
        '/home': (context) => HomeScreen(),
        '/profile': (context) => ProfileScreen(),
        '/favorites': (context) => FavoritesScreen(),
        '/add_post': (context) => AddPostScreen(),
        '/liked_photos': (context) => LikedPhotosScreen(),
      },
    );
  }
}

class SplashWrapper extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Setelah 3 detik, navigasi ke AuthWrapper dengan efek fade
    Future.delayed(Duration(seconds: 1), () {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => AuthWrapper(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation, // Efek fade
              child: child,
            );
          },
          transitionDuration: Duration(milliseconds: 500), // Durasi animasi fade
        ),
      );
    });

    return Scaffold(
      backgroundColor: Colors.black, // Warna background splash screen
      body: Center(
        child: Image.asset('assets/splash_logo.png'), // Gambar splash screen
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.active) {
          User? user = snapshot.data;
          if (user == null) {
            return LoginScreen(); // Navigasi ke LoginScreen jika pengguna belum login
          } else {
            return HomeScreen(); // Navigasi ke HomeScreen jika pengguna sudah login
          }
        } else if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text("Something went wrong! Please try again later."),
            ),
          );
        }
        return Scaffold(
          body: Center(
            child: CircularProgressIndicator(), // Tampilkan loading indicator
          ),
        );
      },
    );
  }
}