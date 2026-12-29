import 'package:flutter/material.dart';

import '../core/build_mode.dart';
import '../services/echo_service.dart';
import '../theme/colors.dart';

class AiHelpScreen extends StatefulWidget {
  const AiHelpScreen({super.key, this.inShell = false});

  final bool inShell;

  @override
  State<AiHelpScreen> createState() => _AiHelpScreenState();
}

class _AiHelpScreenState extends State<AiHelpScreen> {
  static const _suggestions = {
    'Draft an update':
        'Help me draft a short, constructive neighborhood update for a fictional cleanup drive.',
    'Pack a kit': 'What should go in a household preparedness kit?',
    'Plan a check-in': 'How can a household make a communication plan?',
    'Run a drill': 'Help me plan a fictional household evacuation drill.',
  };

  final _service = EchoService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _exchanges = <({String question, String answer, String source})>[];
  bool _openAiAvailable = false;
  bool _localModel = false;
  bool _useOpenAi = false;
  String? _pending;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service.configuration().then((configured) {
      if (mounted) {
        setState(() {
          _openAiAvailable = configured.openAi;
          _localModel = configured.localModel;
        });
      }
    });
  }

  @override
  void dispose() {
    _service.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String value) async {
    final text = value.trim();
    if (_pending != null || text.isEmpty || text.length > 1000) return;
    final useOpenAi = _useOpenAi;
    setState(() {
      _pending = text;
      _error = null;
    });
    _input.clear();
    _scrollToEnd();
    try {
      final start = _exchanges.length > 4 ? _exchanges.length - 4 : 0;
      final reply = await _service.sendMessage([
        for (final exchange in _exchanges.skip(start)) ...[
          {'role': 'user', 'text': exchange.question},
          {'role': 'model', 'text': exchange.answer},
        ],
        {'role': 'user', 'text': text},
      ], useOpenAi: useOpenAi);
      if (!mounted) return;
      setState(() => _exchanges
          .add((question: text, answer: reply.text, source: reply.source)));
    } on AiRequestException catch (error) {
      if (!mounted) return;
      _input.text = text;
      setState(() => _error = error.message);
    } finally {
      if (mounted) {
        setState(() => _pending = null);
        _scrollToEnd();
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final busy = _pending != null;
    final theme = Theme.of(context);
    final content = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                        child: Text('Echo assistance',
                            style: theme.textTheme.titleLarge)),
                    if (!pilotBuild)
                      IconButton(
                        tooltip: 'Voice assistance preview',
                        onPressed: () =>
                            Navigator.of(context).pushNamed('/voice_agent'),
                        icon: const Icon(Icons.mic_none),
                      ),
                    if (_exchanges.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear chat',
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  _exchanges.clear();
                                  _input.clear();
                                  _error = null;
                                }),
                        icon: const Icon(Icons.restart_alt),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  children: [
                    Text(
                        'For training and preparedness. For real emergencies, contact local emergency services.',
                        style: theme.textTheme.bodyMedium),
                    if (_openAiAvailable)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Use OpenAI'),
                        subtitle: const Text(
                            'Sends this chat to OpenAI. Leave out private details.'),
                        value: _useOpenAi,
                        onChanged: busy
                            ? null
                            : (value) => setState(() => _useOpenAi = value),
                      ),
                    if (!_useOpenAi)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                            _localModel
                                ? 'Local AI · Replies run on the preview computer.'
                                : 'Built-in guidance works offline.',
                            style: theme.textTheme.bodySmall),
                      ),
                    if (_exchanges.isEmpty && !busy) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          for (final prompt in _suggestions.entries)
                            ActionChip(
                                label: Text(prompt.key),
                                onPressed: () => _send(prompt.value)),
                        ],
                      ),
                    ],
                    for (final exchange in _exchanges) ...[
                      _Message(
                          text: exchange.question,
                          source: 'You',
                          fromUser: true),
                      _Message(
                          text: exchange.answer,
                          source: switch (exchange.source) {
                            'openai' => 'OpenAI',
                            'local-ai' => 'Local AI',
                            _ => 'Local guidance',
                          }),
                    ],
                    if (_pending case final pending?)
                      _Message(text: pending, source: 'You', fromUser: true),
                    if (busy)
                      const LinearProgressIndicator(
                          semanticsLabel: 'Waiting for a reply'),
                  ],
                ),
              ),
              if (_error case final error?)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Semantics(
                      liveRegion: true,
                      child: Text(error,
                          style: TextStyle(color: theme.colorScheme.error))),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                        child: TextField(
                      controller: _input,
                      enabled: !busy,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: const InputDecoration(
                          hintText: 'Ask about preparedness', counterText: ''),
                    )),
                    IconButton(
                      tooltip: 'Send message',
                      onPressed: busy ? null : () => _send(_input.text),
                      icon: const Icon(Icons.arrow_upward),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return widget.inShell ? content : Scaffold(appBar: AppBar(), body: content);
  }
}

class _Message extends StatelessWidget {
  const _Message(
      {required this.text, required this.source, this.fromUser = false});

  final String text;
  final String source;
  final bool fromUser;

  @override
  Widget build(BuildContext context) => Align(
        alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Card(
          color: fromUser ? C.primaryContainer : C.surface,
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(source, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                SelectableText(text),
              ],
            ),
          ),
        ),
      );
}
