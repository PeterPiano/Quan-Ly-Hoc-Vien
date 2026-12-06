import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MusicAcademyApp());
  // Khởi tạo thông báo ở nền, không chặn màn hình chính
  NotificationService.instance.init().catchError((_) {});
}

class MusicAcademyApp extends StatelessWidget {
  const MusicAcademyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hùng Music Academy - Quản lý Học viên',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E3A8A),
        brightness: Brightness.light,
      ),
      home: const HomeScreen(),
    );
  }
}
