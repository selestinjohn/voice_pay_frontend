import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../services/api_service.dart';
import 'transaction_result_screen.dart';

class SendMoneyScreen extends StatefulWidget {
  final String phoneNumber;

  const SendMoneyScreen({super.key, required this.phoneNumber});

  @override
  State<SendMoneyScreen> createState() => _SendMoneyScreenState();
}

class _SendMoneyScreenState extends State<SendMoneyScreen> {
  late FlutterTts tts;
  late SpeechToText speech;

  bool isSpeechAvailable = false;
  bool isProcessing = false;
  bool isListening = false;
  bool isNavigating = false;

  int step = 0;

  String recipientPhone = "";
  String amount = "";
  String heardText = "Preparing send money...";
  int? transactionId;

  @override
  void initState() {
    super.initState();
    debugPrint("Logged-in sender phone: ${widget.phoneNumber}");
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
        debugPrint("Send screen error: ${error.errorMsg}");
        if (!isProcessing && !isNavigating) {
          await _retryCurrentStep();
        }
      },
    );

    if (!isSpeechAvailable) {
      await _speak("Speech recognition is not available.");
      return;
    }

    await Future.delayed(const Duration(milliseconds: 500));
    await _askCurrentStep();
  }

  Future<void> _speak(String text) async {
    await speech.stop();
    await tts.stop();
    await tts.speak(text);
  }

  Future<void> _askCurrentStep() async {
    if (!mounted || isNavigating) return;

    if (step == 0) {
      setState(() {
        heardText = "Waiting for recipient phone number...";
      });
      await _speak("Please say the recipient phone number.");
    } else if (step == 1) {
      setState(() {
        heardText = "Waiting for amount...";
      });
      await _speak("Please say the amount in shillings.");
    } else if (step == 2) {
      setState(() {
        heardText =
            "Recipient: $recipientPhone. Amount: $amount shillings. Awaiting confirmation.";
      });

      await _speak(
        "You are about to send ${_formatAmountForSpeech(amount)} shillings "
        "to ${_speakDigits(recipientPhone)}. "
        "You are sending from ${_speakDigits(widget.phoneNumber)}. "
        "Say confirm to continue or cancel to stop.",
      );
    }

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

        debugPrint("RAW SPEECH: $text");

        if (mounted) {
          setState(() {
            heardText = "Heard: $text";
          });
        }

        isProcessing = true;
        await speech.stop();

        if (step == 0) {
          final cleanedPhone = _cleanPhone(text);
          debugPrint("FINAL RECIPIENT PHONE: $cleanedPhone");

          if (!_isValidPhone(cleanedPhone)) {
            isProcessing = false;
            await _speak("Invalid phone number. Please try again.");
            await _askCurrentStep();
            return;
          }

          if (cleanedPhone == widget.phoneNumber) {
            isProcessing = false;
            await _speak(
              "You cannot send money to your own number. Please say another recipient number.",
            );
            await _askCurrentStep();
            return;
          }

          setState(() {
            recipientPhone = cleanedPhone;
          });

          step = 1;
          isProcessing = false;
          await _askCurrentStep();
          return;
        }

        if (step == 1) {
          final parsedAmount = _extractNumber(text);
          debugPrint("FINAL SAVED AMOUNT: $parsedAmount");

          if (parsedAmount.isEmpty ||
              int.tryParse(parsedAmount) == null ||
              int.parse(parsedAmount) <= 0) {
            isProcessing = false;
            await _speak("Invalid amount. Please try again.");
            await _askCurrentStep();
            return;
          }

          setState(() {
            amount = parsedAmount;
          });

          step = 2;
          isProcessing = false;
          await _askCurrentStep();
          return;
        }

        if (step == 2) {
          if (text.contains("confirm") ||
              text.contains("yes") ||
              text.contains("okay")) {
            await _startBackendVoiceFlow();
            return;
          }

          if (text.contains("cancel") || text.contains("no")) {
            await _speak("Transaction cancelled.");
            if (!mounted) return;
            Navigator.pop(context);
            return;
          }

          isProcessing = false;
          await _retryCurrentStep();
        }
      },
    );
  }

  String _cleanPhone(String text) {
    final mapped = text
        .toLowerCase()
        .replaceAll("zero", "0")
        .replaceAll("one", "1")
        .replaceAll("two", "2")
        .replaceAll("three", "3")
        .replaceAll("four", "4")
        .replaceAll("five", "5")
        .replaceAll("six", "6")
        .replaceAll("seven", "7")
        .replaceAll("eight", "8")
        .replaceAll("nine", "9");

    return mapped.replaceAll(RegExp(r'[^0-9]'), '');
  }

  bool _isValidPhone(String value) {
    return value.length == 10 && value.startsWith("0");
  }

  String _extractNumber(String text) {
    final lower = text.toLowerCase().trim();

    debugPrint("AMOUNT RAW INPUT: $lower");

    final cleaned = lower
        .replaceAll(",", "")
        .replaceAll("-", " ")
        .replaceAll("shillings", "")
        .replaceAll("shilling", "")
        .replaceAll("tzs", "")
        .replaceAll("tanzania", "")
        .replaceAll("money", "")
        .trim();

    final directNumber = RegExp(r'\d+').firstMatch(cleaned);
    if (directNumber != null) {
      final numberText = directNumber.group(0) ?? "";
      debugPrint("AMOUNT DIRECT NUMBER: $numberText");
      return numberText;
    }

    final numberWords = {
      "zero": 0,
      "one": 1,
      "a": 1,
      "two": 2,
      "to": 2,
      "too": 2,
      "three": 3,
      "tree": 3,
      "four": 4,
      "for": 4,
      "five": 5,
      "six": 6,
      "seven": 7,
      "eight": 8,
      "ate": 8,
      "nine": 9,
      "ten": 10,
      "eleven": 11,
      "twelve": 12,
      "thirteen": 13,
      "fourteen": 14,
      "fifteen": 15,
      "sixteen": 16,
      "seventeen": 17,
      "eighteen": 18,
      "nineteen": 19,
      "twenty": 20,
      "thirty": 30,
      "forty": 40,
      "fifty": 50,
      "sixty": 60,
      "seventy": 70,
      "eighty": 80,
      "ninety": 90,
    };

    int total = 0;
    int current = 0;

    final tokens = cleaned.split(RegExp(r'\s+'));

    for (final token in tokens) {
      final word = token.trim();
      if (word.isEmpty) continue;

      if (RegExp(r'^\d+$').hasMatch(word)) {
        current += int.parse(word);
        continue;
      }

      if (numberWords.containsKey(word)) {
        current += numberWords[word]!;
        continue;
      }

      if (word == "hundred" || word == "hundreds") {
        if (current == 0) current = 1;
        current *= 100;
        continue;
      }

      if (word == "thousand" || word == "thousands") {
        if (current == 0) current = 1;
        total += current * 1000;
        current = 0;
        continue;
      }

      if (word == "million" || word == "millions") {
        if (current == 0) current = 1;
        total += current * 1000000;
        current = 0;
        continue;
      }
    }

    total += current;

    debugPrint("AMOUNT PARSED WORDS: $total");

    if (total <= 0) return "";
    return total.toString();
  }

  String _formatAmountForSpeech(String value) {
    final number = int.tryParse(value);

    if (number == null) return value;

    if (number >= 1000000 && number % 1000000 == 0) {
      return "${number ~/ 1000000} million";
    }

    if (number >= 1000 && number % 1000 == 0) {
      return "${number ~/ 1000} thousand";
    }

    return number.toString();
  }

  String _speakDigits(String value) {
    return value.split("").join(" ");
  }

  Future<void> _startBackendVoiceFlow() async {
    await _speak("Preparing your transaction. Please wait.");

    final firstResponse = await ApiService.processVoice(
      userPhone: widget.phoneNumber,
      text: "send $amount to $recipientPhone",
    );

    if (firstResponse["success"] != true) {
      await _openResult(
        success: false,
        message: firstResponse["message"] ?? "Failed to prepare transaction.",
      );
      return;
    }

    transactionId = firstResponse["transaction_id"] as int?;

    final confirmResponse = await ApiService.processVoice(
      userPhone: widget.phoneNumber,
      text: "confirm",
    );

    if (confirmResponse["success"] == true) {
      await _openResult(
        success: true,
        message: confirmResponse["message"] ??
            "Payment request sent. Please check your phone and enter your mobile money PIN.",
        transactionId: transactionId,
      );
      return;
    }

    final errorText = confirmResponse["error"]?.toString();

    await _openResult(
      success: false,
      message: errorText != null && errorText.isNotEmpty
          ? errorText
          : (confirmResponse["message"] ?? "Transaction confirmation failed."),
      transactionId: transactionId,
    );
  }

  Future<void> _openResult({
    required bool success,
    required String message,
    int? transactionId,
  }) async {
    isNavigating = true;

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionResultScreen(
          success: success,
          message: message,
          phoneNumber: widget.phoneNumber,
          transactionId: transactionId,
        ),
      ),
    );
  }

  Future<void> _retryCurrentStep() async {
    if (isProcessing || isNavigating) return;

    await _speak("Please try again.");
    isProcessing = false;

    await Future.delayed(const Duration(milliseconds: 800));
    await _askCurrentStep();
  }

  @override
  void dispose() {
    tts.stop();
    speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayAmount = amount.isEmpty ? "" : amount;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Send Money"),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                heardText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 20),
              if (recipientPhone.isNotEmpty)
                Text(
                  "Recipient: $recipientPhone",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18),
                ),
              if (displayAmount.isNotEmpty)
                Text(
                  "Amount: $displayAmount shillings",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18),
                ),
              const SizedBox(height: 25),
              Icon(
                isListening ? Icons.mic : Icons.mic_none,
                size: 70,
              ),
            ],
          ),
        ),
      ),
    );
  }
}