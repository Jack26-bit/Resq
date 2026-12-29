import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/build_mode.dart';

class EchoService {
  final _client = http.Client();

  Uri _endpoint(String action) => kIsWeb
      ? Uri.base.resolve('/api/ai/$action')
      : Uri.http('127.0.0.1:8082', '/api/ai/$action');

  Future<({bool openAi, bool localModel})> configuration() async {
    if (pilotBuild) return (openAi: pilotEchoEnabled, localModel: false);
    try {
      final response = await _client.get(_endpoint('status')).timeout(
            const Duration(seconds: 5),
          );
      if (response.statusCode == 200) {
        final status = jsonDecode(response.body);
        return (
          openAi: status['openAiConfigured'] == true,
          localModel: status['localModelConfigured'] == true,
        );
      }
    } catch (_) {
      // The chat request reports errors if the preview server is unreachable.
    }
    return (openAi: false, localModel: false);
  }

  Future<({String text, String source})> sendMessage(
    List<Map<String, String>> messages, {
    required bool useOpenAi,
  }) async {
    final latest = messages.last['text']!;
    final emergency = RegExp(
      r"\b(can(?:not|'t|’t) breathe|unconscious|bleeding heavily|trapped right now|fire right now|immediate danger)\b",
      caseSensitive: false,
    ).hasMatch(latest);
    if (emergency) {
      return (
        text:
            'If someone is in immediate danger, contact local emergency services now. ResQ chat cannot dispatch help.',
        source: 'local'
      );
    }
    if (pilotBuild && !useOpenAi) return _guidance(latest);
    try {
      final token = await FirebaseAuth.instance.currentUser
          ?.getIdToken()
          .timeout(const Duration(seconds: 5));
      if (token == null) {
        throw const AiRequestException('Sign in to use Echo.');
      }

      final response = await _client
          .post(
            pilotBuild
                ? Uri.https(
                    'asia-south1-$pilotProject.cloudfunctions.net', '/echo')
                : _endpoint('chat'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json'
            },
            body: jsonEncode(pilotBuild
                ? {
                    'data': {'messages': messages}
                  }
                : {'messages': messages, 'useOpenAi': useOpenAi}),
          )
          .timeout(const Duration(seconds: 42));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        final error = body['error'];
        throw AiRequestException(switch (error) {
          String message => message,
          {'message': final String message} => message,
          _ => 'Chat is unavailable. Try again or switch to local guidance.',
        });
      }
      final result = pilotBuild ? body['result'] as Map<String, dynamic> : body;
      return (
        text: result['text'] as String,
        source: result['source'] as String
      );
    } on AiRequestException {
      if (!useOpenAi) return _guidance(latest);
      rethrow;
    } catch (_) {
      if (!useOpenAi) return _guidance(latest);
      throw const AiRequestException(
          'Could not reach Echo. Try again or switch to local guidance.');
    }
  }

  ({String text, String source}) _guidance(String input) {
    final text = input.toLowerCase();
    String response;
    if (RegExp(r'\b(kit|supplies|pack|bag)\b').hasMatch(text)) {
      response = 'Start a household checklist with water, shelf-stable food, a '
          'flashlight, batteries, a phone charger and a copy of important contacts. '
          'Review accessibility needs with everyone in your household.';
    } else if (RegExp(r'\b(contact|contacts|communication|check-in|meeting)\b')
        .hasMatch(text)) {
      response =
          'Agree on a meeting point and a backup. Choose someone everyone '
          'can check in with and practice sharing a short status update.';
    } else if (RegExp(r'\b(drill|practice|exercise|plan)\b').hasMatch(text)) {
      response = 'Choose a practice scenario and a meeting point. Walk through '
          'how each person checks in and record one improvement for the next drill.';
    } else {
      response =
          'Choose a preparedness kit, a household communication plan or a '
          'practice drill to get a checklist.';
    }
    return (text: response, source: 'local');
  }

  void dispose() => _client.close();
}

class AiRequestException implements Exception {
  const AiRequestException(this.message);

  final String message;
}
