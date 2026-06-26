import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late FlutterTts tts;
  late SpeechToText speech;

  String name = "";
  String phone = "";
  String passphrase = "";

  String tempValue = "";
  String heardText = "Preparing registration...";

  int step = 0;
  bool isSpeechAvailable = false;
  bool isListening = false;
  bool isProcessing = false;
  bool isNavigating = false;
  bool isConfirmingField = false;
  bool isConfirmingSubmission = false;

  @override
  void initState() {
    super.initState();
    tts = FlutterTts();
    speech = SpeechToText();
    _initAll();
  }

  Future<void> _initAll() async {
    try {
      if (mounted) {
        setState(() {
          heardText = "Initializing voice services...";
        });
      }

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
          debugPrint("Register speech error: ${error.errorMsg}");
          if (isProcessing || isNavigating) return;
          await _retryCurrentStep();
        },
      );

      if (!isSpeechAvailable) {
        if (mounted) {
          setState(() {
            heardText = "Speech recognition unavailable";
          });
        }
        await _speak("Speech recognition is not available on this device.");
        return;
      }

      if (mounted) {
        setState(() {
          heardText = "Voice ready. Starting registration.";
        });
      }

      await Future.delayed(const Duration(milliseconds: 600));
      await _askCurrentStep();
    } catch (e) {
      if (mounted) {
        setState(() {
          heardText = "Initialization failed: $e";
        });
      }
    }
  }

  Future<void> _speak(String text) async {
    await speech.stop();
    await tts.stop();
    await tts.speak(text);
  }

  Future<void> _askCurrentStep() async {
    if (!mounted || isNavigating) return;

    isConfirmingField = false;
    isConfirmingSubmission = false;
    tempValue = "";

    if (step == 0) {
      setState(() {
        heardText = "Waiting for your full name...";
      });
      await _speak("Please say your full name.");
    } else if (step == 1) {
      setState(() {
        heardText = "Waiting for your phone number...";
      });
      await _speak("Please say your phone number digit by digit.");
    } else if (step == 2) {
      setState(() {
        heardText = "Waiting for your passphrase...";
      });
      await _speak("Please say your passphrase.");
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
        final text = result.recognizedWords.trim();

        if (!result.finalResult || text.isEmpty) return;

        if (mounted) {
          setState(() {
            heardText = "Heard: $text";
          });
        }

        isProcessing = true;
        await speech.stop();

        if (isConfirmingSubmission) {
          await _handleSubmitConfirmation(text.toLowerCase());
          return;
        }

        if (isConfirmingField) {
          await _handleFieldConfirmation(text.toLowerCase());
          return;
        }

        await _handleFieldInput(text);
      },
    );
  }

  Future<void> _handleFieldInput(String text) async {
    if (step == 0) {
      tempValue = text;
      await _confirmCurrentField(
        spokenValue: text,
        displayValue: text,
      );
      return;
    }

    if (step == 1) {
      final cleanedPhone = _cleanPhone(text);

      if (!_isValidPhone(cleanedPhone)) {
        isProcessing = false;
        await _speak("That phone number is invalid. Please try again.");
        await Future.delayed(const Duration(milliseconds: 700));
        await _askCurrentStep();
        return;
      }

      tempValue = cleanedPhone;
      await _confirmCurrentField(
        spokenValue: _speakDigits(cleanedPhone),
        displayValue: cleanedPhone,
      );
      return;
    }

    if (step == 2) {
      tempValue = text;
      await _confirmCurrentField(
        spokenValue: "your passphrase",
        displayValue: text,
        maskDisplay: true,
      );
      return;
    }
  }

  Future<void> _confirmCurrentField({
    required String spokenValue,
    required String displayValue,
    bool maskDisplay = false,
  }) async {
    isConfirmingField = true;

    if (mounted) {
      setState(() {
        heardText = maskDisplay
            ? "Heard your passphrase. Say yes or no."
            : "Heard: $displayValue. Say yes or no.";
      });
    }

    await _speak(
      "I heard $spokenValue. Say yes to continue or no to repeat.",
    );

    isProcessing = false;
    await Future.delayed(const Duration(milliseconds: 900));
    await _listen();
  }

  Future<void> _handleFieldConfirmation(String text) async {
    if (text.contains("yes")) {
      if (step == 0) {
        name = tempValue;
      } else if (step == 1) {
        phone = tempValue;
      } else if (step == 2) {
        passphrase = tempValue;
      }

      step++;

      if (step < 3) {
        isProcessing = false;
        await Future.delayed(const Duration(milliseconds: 500));
        await _askCurrentStep();
        return;
      }

      await _askFinalConfirmation();
      return;
    }

    if (text.contains("no")) {
      isProcessing = false;
      await _speak("Okay, let's try again.");
      await Future.delayed(const Duration(milliseconds: 700));
      await _askCurrentStep();
      return;
    }

    isProcessing = false;
    await _speak("Please say yes or no.");
    await Future.delayed(const Duration(milliseconds: 700));
    await _listen();
  }

  Future<void> _askFinalConfirmation() async {
    isConfirmingField = false;
    isConfirmingSubmission = true;

    if (mounted) {
      setState(() {
        heardText =
            "Name: $name, Phone: $phone. Say confirm or cancel.";
      });
    }

    await _speak(
      "Your name is $name. Your phone number is ${_speakDigits(phone)}. "
      "Say confirm to create your account or cancel to stop.",
    );

    isProcessing = false;
    await Future.delayed(const Duration(milliseconds: 1000));
    await _listen();
  }

  Future<void> _handleSubmitConfirmation(String text) async {
    if (text.contains("confirm")) {
      await _registerUser();
      return;
    }

    if (text.contains("cancel")) {
      isProcessing = false;
      step = 0;
      name = "";
      phone = "";
      passphrase = "";
      await _speak("Registration cancelled.");
      await Future.delayed(const Duration(milliseconds: 700));
      await _askCurrentStep();
      return;
    }

    isProcessing = false;
    await _speak("Please say confirm or cancel.");
    await Future.delayed(const Duration(milliseconds: 700));
    await _listen();
  }

  Future<void> _registerUser() async {
    if (mounted) {
      setState(() {
        heardText = "Sending registration to server...";
      });
    }

    await _speak("Registering your account. Please wait.");

    final response = await ApiService.registerUser(
      name: name,
      phone: phone,
      passphrase: passphrase,
    );

    if (response["success"] == true) {
      await _speak("Registration successful.");

      if (!mounted) return;
      isNavigating = true;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeScreen(phoneNumber: phone),
        ),
      );
    } else {
      final message = response["message"] ?? "Registration failed";

      if (mounted) {
        setState(() {
          heardText = message;
        });
      }

      await _speak(message);

      isProcessing = false;
      isConfirmingSubmission = false;
      step = 0;

      await Future.delayed(const Duration(milliseconds: 900));
      await _askCurrentStep();
    }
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

  String _speakDigits(String value) {
    return value.split("").join(" ");
  }

  Future<void> _retryCurrentStep() async {
    if (isProcessing || isNavigating) return;

    await _speak("I did not catch that. Please try again.");
    await Future.delayed(const Duration(milliseconds: 700));

    isProcessing = false;

    if (isConfirmingSubmission || isConfirmingField) {
      await _listen();
    } else {
      await _askCurrentStep();
    }
  }

  Future<void> _manualStart() async {
    if (isNavigating) return;

    step = 0;
    name = "";
    phone = "";
    passphrase = "";
    tempValue = "";
    isProcessing = false;
    isConfirmingField = false;
    isConfirmingSubmission = false;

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
    return Scaffold(
      appBar: AppBar(
        title: const Text("Register"),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                step < 3 ? "Step ${step + 1}/3" : "Final Confirmation",
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 20),
              Text(
                heardText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 20),
              Icon(
                isListening ? Icons.mic : Icons.mic_none,
                size: 60,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _manualStart,
                child: const Text("Start Registration"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}