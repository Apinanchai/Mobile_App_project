import 'package:flutter/material.dart';
import 'screens/welcome_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_feed_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/favorite_store.dart';
import 'screens/recipe_social_actions.dart';
import 'screens/notification_store.dart';
import 'services/api.dart';
// import 'screens/recipe_detail_screen.dart';
// import 'screens/edit_recipe_screen.dart';
// import 'screens/saved_favorite_screen.dart'; 
// import 'screens/favorite_store.dart';
// import 'screens/app_bottom_nav.dart';

/// ใช้พากลับหน้าแรกจากที่ไหนก็ได้ (เช่น token หมดอายุ)
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  // backend ตอบ 401 (token หมดอายุ / ถูกออกจากระบบ) → ล้างข้อมูลแล้วกลับหน้าแรก
  ApiClient.onUnauthorized = () {
    Session.clear();
    FavoriteStore.clear();
    RecipeSocialStore.instance.clear();
    NotificationStore.clear();
    appNavigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (r) => false);
    final ctx = appNavigatorKey.currentContext;
    if (ctx != null) {
      ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
        const SnackBar(content: Text('เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง')),
      );
    }
  };
  runApp(const DormKitchenApp());
}

class DormKitchenApp extends StatelessWidget {
  const DormKitchenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'ครัวเด็กหอ',

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF6F0),

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC65A2B),
          primary: const Color(0xFFC65A2B),
          surface: const Color(0xFFFAF6F0),
        ),

        fontFamily: 'Roboto',

        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFAF6F0),
          foregroundColor: Color(0xFF302B27),
          elevation: 0,
        ),
      ),

      home: const WelcomeScreen(),

      routes: {
        '/login': (context) => const LoginScreen(),

        '/register': (context) => const RegisterScreen(),

        // ให้กด refresh บนเว็บที่ /home หรือ /admin แล้วเปิดหน้าเดิมได้
        // (ถ้ายังไม่ได้ login หรือ token หมดอายุ backend ตอบ 401 → กลับหน้า /login เอง)
        '/home': (context) => const HomeFeedScreen(),
        '/admin': (context) => const AdminDashboardScreen(),
      },
    );
  }
}

class TemporaryScreen extends StatelessWidget {
  final String title;

  const TemporaryScreen({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: Center(
        child: Text(title),
      ),
    );
  }
}
 