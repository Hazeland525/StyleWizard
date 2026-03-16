import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/style_session.dart';
import '../services/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/gold_button.dart';
import '../widgets/step_indicator.dart';
import 'results_screen.dart';

class StylingScreen extends StatefulWidget {
  const StylingScreen({super.key});

  @override
  State<StylingScreen> createState() => _StylingScreenState();
}

class _StylingScreenState extends State<StylingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;
  late final AnimationController _agentPulseController;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  bool _sessionStarted = false; // ignore: unused_field

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    _agentPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _entryController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startSession());
  }

  @override
  void dispose() {
    _entryController.dispose();
    _agentPulseController.dispose();
    _scrollController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _startSession() async {
    final provider = context.read<SessionProvider>();
    setState(() => _sessionStarted = true);
    await provider.startLiveAgent();
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _requestSuggestions() async {
    final provider = context.read<SessionProvider>();
    await provider.requestOutfitSuggestions();
    provider.completeSession();

    if (!context.mounted) return;
    Navigator.of(context).push(_fadeRoute(const ResultsScreen()));
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();
    FocusScope.of(context).unfocus();
    await context.read<SessionProvider>().sendUserMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SessionProvider>(
      builder: (context, provider, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: FadeTransition(
              opacity: _fadeIn,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
                    child: ScreenHeader(
                      title: 'Live Styling\nSession',
                      subtitle: null,
                      currentStep: 3,
                      totalSteps: 4,
                      onBack: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _AgentStatusBar(
                    state: provider.state,
                    pulseController: _agentPulseController,
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _ConversationFeed(
                      messages: provider.conversation,
                      scrollController: _scrollController,
                      agentState: provider.state,
                    ),
                  ),
                  _SessionControls(
                    provider: provider,
                    messageController: _messageController,
                    onRequestSuggestions: _requestSuggestions,
                    onInterrupt: () => provider.interruptAgent(),
                    onSendMessage: _sendMessage,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AgentStatusBar extends StatelessWidget {
  final SessionState state;
  final AnimationController pulseController;

  const _AgentStatusBar(
      {required this.state, required this.pulseController});

  String get _statusText {
    switch (state) {
      case SessionState.agentThinking:
        return 'Analyzing your wardrobe...';
      case SessionState.agentSpeaking:
        return 'StyleCast is speaking';
      case SessionState.generatingMoodBoard:
        return 'Generating mood boards...';
      case SessionState.idle:
        return 'Listening...';
      default:
        return 'Connected';
    }
  }

  Color get _statusColor {
    switch (state) {
      case SessionState.agentThinking:
        return AppColors.gold;
      case SessionState.agentSpeaking:
        return AppColors.success;
      case SessionState.generatingMoodBoard:
        return AppColors.goldLight;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 28),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: pulseController,
            builder: (_, __) => Transform.scale(
              scale: state == SessionState.agentSpeaking
                  ? 1.0 + pulseController.value * 0.3
                  : 1.0,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _statusColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _statusColor.withOpacity(0.5),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            _statusText,
            style: TextStyle(
              fontSize: 12,
              color: _statusColor,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
            ),
          ),
          const Spacer(),
          if (state == SessionState.agentThinking)
            _ThinkingDots(),
        ],
      ),
    );
  }
}

class _ThinkingDots extends StatefulWidget {
  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay = i / 3;
            final t = (_controller.value + 1 - delay) % 1.0;
            final opacity = sin(t * pi).clamp(0.2, 1.0);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.gold.withOpacity(opacity),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}

class _ConversationFeed extends StatelessWidget {
  final List<AgentMessage> messages;
  final ScrollController scrollController;
  final SessionState agentState;

  const _ConversationFeed({
    required this.messages,
    required this.scrollController,
    required this.agentState,
  });

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) {
      return const Center(
        child: _SessionInitPlaceholder(),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
      itemCount: messages.length,
      itemBuilder: (_, index) {
        final message = messages[index];
        return _MessageBubble(message: message);
      },
    );
  }
}

class _SessionInitPlaceholder extends StatelessWidget {
  const _SessionInitPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: AppColors.goldGradient,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.background,
            size: 28,
          ),
        ),
        const SizedBox(height: 20),
        const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.gold,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Connecting to your style advisor...',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final AgentMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isAgent = message.isAgent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isAgent ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (isAgent) ...[
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(right: 10, top: 2),
              decoration: BoxDecoration(
                gradient: AppColors.goldGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.background,
                size: 14,
              ),
            ),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isAgent
                    ? AppColors.surface
                    : AppColors.gold.withOpacity(0.12),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isAgent ? 4 : 16),
                  topRight: Radius.circular(isAgent ? 16 : 4),
                  bottomLeft: const Radius.circular(16),
                  bottomRight: const Radius.circular(16),
                ),
                border: Border.all(
                  color: isAgent
                      ? AppColors.border
                      : AppColors.gold.withOpacity(0.3),
                  width: 0.5,
                ),
              ),
              child: Text(
                message.text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isAgent
                          ? AppColors.textPrimary
                          : AppColors.textPrimary,
                      height: 1.6,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionControls extends StatelessWidget {
  final SessionProvider provider;
  final TextEditingController messageController;
  final VoidCallback onRequestSuggestions;
  final VoidCallback onInterrupt;
  final VoidCallback onSendMessage;

  const _SessionControls({
    required this.provider,
    required this.messageController,
    required this.onRequestSuggestions,
    required this.onInterrupt,
    required this.onSendMessage,
  });

  bool get _canRequestSuggestions =>
      provider.conversation.isNotEmpty &&
      provider.state != SessionState.agentThinking &&
      provider.state != SessionState.agentSpeaking;

  bool get _canSend =>
      provider.state != SessionState.agentThinking &&
      provider.conversation.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Column(
        children: [
          // Message input row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: messageController,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                  decoration: InputDecoration(
                    hintText: 'Ask a follow-up question…',
                    hintStyle: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textMuted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          const BorderSide(color: AppColors.border, width: 0.5),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          const BorderSide(color: AppColors.border, width: 0.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          const BorderSide(color: AppColors.gold, width: 1),
                    ),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _canSend ? onSendMessage() : null,
                  textInputAction: TextInputAction.send,
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(onTap: _canSend ? onSendMessage : null),
            ],
          ),
          const SizedBox(height: 12),
          if (provider.state == SessionState.agentSpeaking)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GoldOutlineButton(
                label: 'Interrupt',
                icon: Icons.pause_rounded,
                onPressed: onInterrupt,
              ),
            ),
          GoldButton(
            label: 'Show Me My Looks',
            icon: Icons.style_rounded,
            onPressed: _canRequestSuggestions ? onRequestSuggestions : null,
            isLoading: provider.state == SessionState.generatingMoodBoard,
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final VoidCallback? onTap;

  const _SendButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          gradient: enabled ? AppColors.goldGradient : null,
          color: enabled ? null : AppColors.surface,
          shape: BoxShape.circle,
          border: enabled
              ? null
              : Border.all(color: AppColors.border, width: 0.5),
        ),
        child: Icon(
          Icons.send_rounded,
          size: 18,
          color: enabled ? AppColors.background : AppColors.textMuted,
        ),
      ),
    );
  }
}

PageRoute _fadeRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (_, animation, __) => page,
    transitionDuration: const Duration(milliseconds: 600),
    reverseTransitionDuration: const Duration(milliseconds: 400),
    transitionsBuilder: (_, animation, __, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}
