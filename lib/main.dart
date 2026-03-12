import 'package:flutter/material.dart';

import 'cashier_page.dart';
import 'database/database_helper.dart';
import 'login_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ULU COFFE',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6D4C41)),
        useMaterial3: true,
      ),
      routes: {
        '/login': (_) => const LoginPage(),
        '/cashier': (_) => const CashierPage(),
      },
      home: const AppEntryPage(),
    );
  }
}

class AppEntryPage extends StatefulWidget {
  const AppEntryPage({super.key});

  @override
  State<AppEntryPage> createState() => _AppEntryPageState();
}

class _AppEntryPageState extends State<AppEntryPage> {
  late Future<Map<String, dynamic>> futureSettings;

  @override
  void initState() {
    super.initState();
    futureSettings = DatabaseHelper.instance.getAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: futureSettings,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text(
                  'Terjadi error saat membuka aplikasi: ${snapshot.error}'),
            ),
          );
        }

        final settings = snapshot.data ?? {};
        final activeUserName =
            settings['active_user_name']?.toString().trim() ?? '';
        final activeUserRole =
            settings['active_user_role']?.toString().trim() ?? '';

        if (activeUserName.isEmpty || activeUserRole.isEmpty) {
          return const LoginPage();
        }

        return const CashierPage();
      },
    );
  }
}
