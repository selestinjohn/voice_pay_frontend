import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class CheckBalanceScreen extends StatefulWidget {
  final String phoneNumber;

  const CheckBalanceScreen({super.key, required this.phoneNumber});

  @override
  State<CheckBalanceScreen> createState() => _CheckBalanceScreenState();
}

class _CheckBalanceScreenState extends State<CheckBalanceScreen> {
  late FlutterTts tts;
  String message = "Checking balance...";

  @override
  void initState() {
    super.initState();
    tts = FlutterTts();
    _checkBalance();
  }

  Future<void> _checkBalance() async {
    await tts.setLanguage("en-US");
    await tts.setSpeechRate(0.4);
    await tts.awaitSpeakCompletion(true);

    final response = await ApiService.checkBalance(
      phone: widget.phoneNumber,
    );

    if (response["success"] == true) {
      final balance = response["balance"];
      setState(() {
        message = "Your balance is $balance shillings";
      });
      await tts.speak("Your balance is $balance shillings");
    } else {
      setState(() {
        message = response["message"] ?? "Failed to check balance";
      });
      await tts.speak(message);
    }
  }

  Future<void> _goHome() async {
    await tts.stop();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(phoneNumber: widget.phoneNumber),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text("Check Balance"),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _goHome,
                child: const Text("Back to Home"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}