import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:student_server/screen/login.dart';
// Stripe imports removed:
// import 'package:flutter_stripe/flutter_stripe.dart';
// import 'package:http/http.dart' as http;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: 'https://kyfjjvupzwpnwskledqo.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imt5ZmpqdnVwendwbndza2xlZHFvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTYyMDI4NzYsImV4cCI6MjA3MTc3ODg3Nn0.npvhkGrJUNEJAP69lUCvEjZXx30DN6svswfuxsEq6eY',
  );

  // Stripe initialization removed.
  // Stripe.publishableKey = 'pk_test_...';

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Supabase Demo',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const LoginPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}
