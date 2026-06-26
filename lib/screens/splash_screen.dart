import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'auth_choice_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late FlutterTts tts;

  @override
  void initState() {
    super.initState();
    tts = FlutterTts();
    _startApp();
  }

  Future<void> _setupTts() async {
    await tts.setLanguage("en-US");
    await tts.setSpeechRate(0.4);
    await tts.awaitSpeakCompletion(true);
  }

  Future<void> _speak(String text) async {
    await tts.stop();
    await tts.speak(text);
  }

  Future<void> _startApp() async {
    await _setupTts();
    await _speak("Welcome to Voice Pay");

    // Give a small pause after speech finishes
    await Future.delayed(const Duration(milliseconds: 1200));

    await tts.stop();

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const AuthChoiceScreen(),
      ),
    );
  }

  @override
  void dispose() {
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          "Voice Pay",
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}