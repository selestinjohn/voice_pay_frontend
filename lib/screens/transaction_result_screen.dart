import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/api_service.dart';
import 'home_screen.dart';

class TransactionResultScreen extends StatefulWidget {
  final bool success;
  final String message;
  final String phoneNumber;
  final int? transactionId;

  const TransactionResultScreen({
    super.key,
    required this.success,
    required this.message,
    required this.phoneNumber,
    this.transactionId,
  });

  @override
  State<TransactionResultScreen> createState() =>
      _TransactionResultScreenState();
}

class _TransactionResultScreenState extends State<TransactionResultScreen> {
  late FlutterTts tts;
  Timer? pollTimer;

  String currentMessage = "";
  String currentStatus = "processing";
  bool finalSuccess = false;
  bool hasSpokenFinalMessage = false;

  @override
  void initState() {
    super.initState();
    tts = FlutterTts();
    currentMessage = widget.message;
    finalSuccess = widget.success;
    _initTts();
  }

  Future<void> _initTts() async {
    await tts.setLanguage("en-US");
    await tts.setSpeechRate(0.4);
    await tts.awaitSpeakCompletion(true);

    await tts.speak(currentMessage);

    if (widget.transactionId != null) {
      _startPolling();
    }
  }

  void _startPolling() {
    pollTimer?.cancel();
    pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      await _checkTransactionStatus();
    });
  }

  Future<void> _checkTransactionStatus() async {
    if (widget.transactionId == null) return;

    final response = await ApiService.getTransactionStatus(
      transactionId: widget.transactionId!,
    );

    if (response["success"] != true) return;

    final transaction = response["transaction"] as Map<String, dynamic>? ?? {};
    final status = (transaction["status"] ?? "").toString();

    String newMessage = currentMessage;
    bool isFinal = false;
    bool successState = false;

    if (status == "awaiting_confirmation") {
      newMessage = "Transaction is waiting for confirmation.";
    } else if (status == "payment_pending") {
      newMessage =
          "Payment request sent. Please complete the payment on your phone.";
    } else if (status == "processing") {
      newMessage =
          "Your payment was received and the transfer is being processed.";
    } else if (status == "completed") {
      newMessage = "Money sent successfully.";
      isFinal = true;
      successState = true;
    } else if (status == "failed") {
      newMessage = "Transaction failed.";
      isFinal = true;
      successState = false;
    } else if (status == "cancelled") {
      newMessage = "Transaction was cancelled.";
      isFinal = true;
      successState = false;
    }

    if (!mounted) return;

    setState(() {
      currentStatus = status;
      currentMessage = newMessage;
      finalSuccess = successState;
    });

    if (isFinal) {
      pollTimer?.cancel();

      if (!hasSpokenFinalMessage) {
        hasSpokenFinalMessage = true;
        await tts.stop();
        await tts.speak(newMessage);
      }
    }
  }

  Future<void> _goHome() async {
    pollTimer?.cancel();
    await tts.stop();

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(phoneNumber: widget.phoneNumber),
      ),
      (route) => false,
    );
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool showSuccessIcon =
        currentStatus == "completed" ||
        (currentStatus != "failed" &&
            currentStatus != "cancelled" &&
            finalSuccess);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Transaction Result"),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                showSuccessIcon ? Icons.check_circle : Icons.error,
                size: 100,
              ),
              const SizedBox(height: 20),
              Text(
                currentMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 12),
              Text(
                "Status: $currentStatus",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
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