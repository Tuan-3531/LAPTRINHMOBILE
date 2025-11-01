import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // Thêm import này
import 'package:intl/date_symbol_data_local.dart'; // Thêm import này

import 'providers/cart_provider.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

// Chuyển main thành hàm async để chờ Firebase khởi tạo
void main() async {
  // Đảm bảo các widget đã được khởi tạo trước khi chạy Firebase
  WidgetsFlutterBinding.ensureInitialized();
  // Khởi tạo Firebase
  await Firebase.initializeApp();
  // THÊM CÁC DÒNG NÀY: Khởi tạo locale Tiếng Việt cho việc định dạng
  await initializeDateFormatting('vi_VN', null);
  // Thiết lập định dạng số mặc định là Tiếng Việt
  Intl.defaultLocale = 'vi_VN';
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => CartProvider(),
      child: MaterialApp(
        title: 'Cửa Hàng Demo',
        theme: ThemeData(
          primarySwatch: Colors.teal,
          colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.teal)
              .copyWith(secondary: Colors.amber),
          fontFamily: 'Lato',
        ),
        debugShowCheckedModeBanner: false,
        // Dùng StreamBuilder để tự động kiểm tra trạng thái đăng nhập
        home: StreamBuilder(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (ctx, userSnapshot) {
            // Nếu đang chờ kết nối, hiển thị màn hình chờ
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            }
            // Nếu đã có dữ liệu người dùng (đã đăng nhập), vào HomeScreen
            if (userSnapshot.hasData) {
              final username = userSnapshot.data!.email!.split('@')[0];
              return HomeScreen(username: username);
            }
            // Nếu không, quay về LoginScreen
            return const LoginScreen();
          },
        ),
        builder: EasyLoading.init(),
      ),
    );
  }
}

