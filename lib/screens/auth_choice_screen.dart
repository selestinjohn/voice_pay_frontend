import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'register_screen.dart';
import 'login_screen.dart';

class AuthChoiceScreen extends StatefulWidget {
  const AuthChoiceScreen({super.key});

  @override
  State<AuthChoiceScreen> createState() => _AuthChoiceScreenState();
}

class _AuthChoiceScreenState extends State<AuthChoiceScreen> {
  late FlutterTts tts;
  late SpeechToText speech;

  bool isSpeechAvailable = false;
  bool isProcessing = false;
  bool isListening = false;
  bool isNavigating = false;

  String heardText = "Choose register or login";

  @override
  void initState() {
    super.initState();
    tts = FlutterTts();
    speech = SpeechToText();
    _initAll();
  }

  Future<void> _initAll() async {
    await tts.setLanguage("en-US");
    await tts.setSpeechRate(0.4);
    await tts.awaitSpeakCompletion(true);

    isSpeechAvailable = await speech.initialize(
      debugLogging: true,
      onStatus: (status) {
        if (mounted) {
          setState(() {
            isListening = status == "listening";
          });
        }
      },
      onError: (error) async {
        debugPrint("Auth speech error: ${error.errorMsg}");
        if (!isProcessing && !isNavigating) {
          await _retry();
        }
      },
    );

    if (!isSpeechAvailable) {
      await _speak("Speech recognition is not available.");
      return;
    }

    await _startListeningFlow();
  }

  Future<void> _speak(String text) async {
    await speech.stop();
    await tts.stop();
    await tts.speak(text);
  }

  Future<void> _startListeningFlow() async {
    await _speak(
      "Say register to create a new account or login to access your account.",
    );

    if (!mounted) return;

    setState(() {
      heardText = "Say: register or login";
    });

    await Future.delayed(const Duration(milliseconds: 1000));
    await _listen();
  }

  Future<void> _listen() async {
    if (!isSpeechAvailable || isProcessing || isNavigating) return;

    await speech.stop();
    await Future.delayed(const Duration(milliseconds: 300));

    await speech.listen(
      localeId: "en_US",
      listenMode: ListenMode.dictation,
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 4),
      partialResults: false,
      cancelOnError: true,
      onResult: (result) async {
        final text = result.recognizedWords.trim().toLowerCase();

        if (!result.finalResult || text.isEmpty) return;

        if (mounted) {
          setState(() {
            heardText = "Heard: $text";
          });
        }

        isProcessing = true;
        await speech.stop();

        if (text.contains("register")) {
          isNavigating = true;
          await _speak("Opening registration.");

          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => const RegisterScreen(),
            ),
          );
          return;
        }

        if (text.contains("login")) {
          isNavigating = true;
          await _speak("Opening login.");

          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => const LoginScreen(),
            ),
          );
          return;
        }

        isProcessing = false;
        await _retry();
      },
    );
  }

  Future<void> _retry() async {
    if (isNavigating) return;

    await _speak("Please say register or login.");

    if (!mounted) return;

    setState(() {
      heardText = "Say: register or login";
    });

    isProcessing = false;

    await Future.delayed(const Duration(milliseconds: 1000));
    await _listen();
  }

  Future<void> _openRegister() async {
    isNavigating = true;
    await speech.stop();
    await tts.stop();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(),
      ),
    );
  }

  Future<void> _openLogin() async {
    isNavigating = true;
    await speech.stop();
    await tts.stop();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
    );
  }

  @override
  void dispose() {
    tts.stop();
    speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Voice Pay"),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "Choose Register or Login",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                heardText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(height: 25),
              Icon(
                isListening ? Icons.mic : Icons.mic_none,
                size: 60,
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _openRegister,
                child: const Text("Register"),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _openLogin,
                child: const Text("Login"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}