import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../services/api_service.dart';
import 'check_balance_screen.dart';
import 'send_money_screen.dart';

class HomeScreen extends StatefulWidget {
  final String phoneNumber; // logged-in user = sender

  const HomeScreen({super.key, required this.phoneNumber});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late FlutterTts tts;
  late SpeechToText speech;

  bool isSpeechAvailable = false;
  bool isProcessing = false;
  bool isListening = false;
  bool isNavigating = false;

  String heardText = "Say send money or check balance";

  @override
  void initState() {
    super.initState();
    debugPrint("HomeScreen logged-in phone: ${widget.phoneNumber}");
    tts = FlutterTts();
    speech = SpeechToText();
    _initAll();
  }

  Future<void> _initAll() async {
    try {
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
          debugPrint("Home speech error: ${error.errorMsg}");
          if (!isProcessing && !isNavigating) {
            await _retry();
          }
        },
      );

      if (!isSpeechAvailable) {
        await _speak("Speech recognition is not available.");
        return;
      }

      await Future.delayed(const Duration(milliseconds: 500));
      await _startListeningFlow();
    } catch (e) {
      if (mounted) {
        setState(() {
          heardText = "Home initialization failed: $e";
        });
      }
    }
  }

  Future<void> _speak(String text) async {
    await speech.stop();
    await tts.stop();
    await tts.speak(text);
  }

  Future<void> _startListeningFlow() async {
    if (!mounted) return;

    setState(() {
      heardText = "Say send money or check balance";
    });

    await _speak(
      "Welcome to Voice Pay. Your number is ${widget.phoneNumber}. "
      "Say send money to transfer funds or say check balance to hear your balance.",
    );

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

        await _processCommand(text);
      },
    );
  }

  Future<void> _processCommand(String text) async {
    if (text.contains("balance")) {
      await _speak("Checking your balance.");

      final response = await ApiService.checkBalance(
        phone: widget.phoneNumber,
      );

      if (!mounted) return;

      if (response["success"] == true) {
        final balance = response["balance"];
        setState(() {
          heardText = "Your balance is $balance shillings";
        });
        await _speak("Your balance is $balance shillings.");
      } else {
        final message = response["message"] ?? "Failed to check balance";
        setState(() {
          heardText = message;
        });
        await _speak(message);
      }

      isProcessing = false;
      await Future.delayed(const Duration(milliseconds: 1000));
      await _listen();
      return;
    }

    if (text.contains("send")) {
      isNavigating = true;
      await _speak("Opening send money.");

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SendMoneyScreen(phoneNumber: widget.phoneNumber),
        ),
      );
      return;
    }

    isProcessing = false;
    await _retry();
  }

  Future<void> _retry() async {
    if (isNavigating) return;

    await _speak("Please say send money or check balance.");

    if (!mounted) return;
    setState(() {
      heardText = "Say send money or check balance";
    });

    isProcessing = false;

    await Future.delayed(const Duration(milliseconds: 1000));
    await _listen();
  }

  Future<void> _openSendMoney() async {
    isNavigating = true;
    await speech.stop();
    await tts.stop();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SendMoneyScreen(phoneNumber: widget.phoneNumber),
      ),
    );
  }

  Future<void> _openCheckBalance() async {
    isNavigating = true;
    await speech.stop();
    await tts.stop();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CheckBalanceScreen(phoneNumber: widget.phoneNumber),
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
                "Say Send Money or Check Balance",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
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
                onPressed: _openSendMoney,
                child: const Text("Send Money"),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _openCheckBalance,
                child: const Text("Check Balance"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}