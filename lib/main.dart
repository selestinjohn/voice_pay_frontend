import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';

void main() {
  runApp(const VoicePayApp());
}

class VoicePayApp extends StatelessWidget {
  const VoicePayApp({super.key});

  @override
  Widget build(BuildContext context) { 
    return MaterialApp(
      title: 'Voice Pay',
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
    );
  }
}