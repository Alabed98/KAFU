import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_composer_bars.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/providers/media_providers.dart';
import 'package:kafu/services/media_service.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom chat composer with text/emoji input, reply/edit preview banner,
/// image/video/poll attachments, and voice recording with 5-minute countdown.
class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.isGroupChat,
    required this.replyingTo,
    required this.replyingSenderName,
    required this.editingMessage,
    required this.onCancelReply,
    required this.onCancelEdit,
    required this.onSendText,
    required this.onSaveEdit,
    required this.onMediaPicked,
    required this.onOpenCreatePoll,
    required this.onError,
  });

  final TextEditingController controller;
  final bool isGroupChat;
  final ChatMessage? replyingTo;
  final String? replyingSenderName;
  final ChatMessage? editingMessage;
  final VoidCallback onCancelReply;
  final VoidCallback onCancelEdit;
  final Future<void> Function(String text) onSendText;
  final Future<void> Function(ChatMessage message, String newText) onSaveEdit;
  final Future<void> Function(PickedMediaFile media) onMediaPicked;
  final VoidCallback onOpenCreatePoll;
  final void Function(AppFailure failure) onError;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  bool _showEmojiTray = false;
  bool _isRecording = false;
  bool _isBusyMedia = false;
  Duration _recordingElapsed = Duration.zero;
  StreamSubscription<Duration>? _durationSub;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    unawaited(_durationSub?.cancel());
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _insertEmoji(String emoji) {
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final nextText = text.replaceRange(start, end, emoji);
    widget.controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  Future<void> _submitText() async {
    final trimmed = widget.controller.text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final editing = widget.editingMessage;
    if (editing != null) {
      await widget.onSaveEdit(editing, trimmed);
      return;
    }
    widget.controller.clear();
    await widget.onSendText(trimmed);
  }

  Future<void> _showAttachmentMenu() async {
    final choice = await showChatAttachmentSheet(
      context,
      isGroupChat: widget.isGroupChat,
    );
    if (!mounted || choice == null) {
      return;
    }
    if (choice == ChatAttachmentChoice.createPoll) {
      widget.onOpenCreatePoll();
      return;
    }

    setState(() => _isBusyMedia = true);
    try {
      final picker = ref.read(chatMediaPickerProvider);
      final PickedMediaFile? picked = switch (choice) {
        ChatAttachmentChoice.imageGallery => await picker.pickImage(
          source: ImageSource.gallery,
        ),
        ChatAttachmentChoice.imageCamera => await picker.pickImage(
          source: ImageSource.camera,
        ),
        ChatAttachmentChoice.videoGallery => await picker.pickVideo(
          source: ImageSource.gallery,
        ),
        ChatAttachmentChoice.createPoll => null,
      };
      if (picked != null && mounted) {
        await widget.onMediaPicked(picked);
      }
    } on AppFailure catch (failure) {
      widget.onError(failure);
    } catch (_) {
      widget.onError(const UnknownFailure(debugCode: 'chat-media-pick'));
    } finally {
      if (mounted) {
        setState(() => _isBusyMedia = false);
      }
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_isRecording || _isBusyMedia) {
      return;
    }
    final recorder = ref.read(voiceMessageRecorderProvider);
    final previousSub = _durationSub;
    _durationSub = null;
    if (previousSub != null) {
      unawaited(previousSub.cancel());
    }
    try {
      _durationSub = recorder.durationStream.listen((elapsed) {
        if (!mounted) {
          return;
        }
        setState(() => _recordingElapsed = elapsed);
        if (elapsed.inSeconds >= AppConstants.maxVoiceDurationSeconds &&
            _isRecording) {
          unawaited(_stopAndSendVoiceRecording());
        }
      });
      await recorder.startRecording();
      if (mounted) {
        setState(() {
          _isRecording = true;
          _recordingElapsed = Duration.zero;
          _showEmojiTray = false;
        });
      }
    } on AppFailure catch (failure) {
      final sub = _durationSub;
      _durationSub = null;
      if (sub != null) {
        unawaited(sub.cancel());
      }
      widget.onError(failure);
    } catch (_) {
      final sub = _durationSub;
      _durationSub = null;
      if (sub != null) {
        unawaited(sub.cancel());
      }
      widget.onError(const UnknownFailure(debugCode: 'voice-record-start'));
    }
  }

  Future<void> _stopAndSendVoiceRecording() async {
    if (!_isRecording) {
      return;
    }
    final recorder = ref.read(voiceMessageRecorderProvider);
    final sub = _durationSub;
    _durationSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    setState(() {
      _isRecording = false;
      _isBusyMedia = true;
    });
    try {
      final media = await recorder.stopRecording();
      if (media != null && mounted) {
        await widget.onMediaPicked(media);
      }
    } on AppFailure catch (failure) {
      widget.onError(failure);
    } catch (_) {
      widget.onError(const UnknownFailure(debugCode: 'voice-record-stop'));
    } finally {
      if (mounted) {
        setState(() {
          _isBusyMedia = false;
          _recordingElapsed = Duration.zero;
        });
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    if (!_isRecording) {
      return;
    }
    final recorder = ref.read(voiceMessageRecorderProvider);
    final sub = _durationSub;
    _durationSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    setState(() {
      _isRecording = false;
      _recordingElapsed = Duration.zero;
    });
    try {
      await recorder.cancelRecording();
    } catch (_) {
      // Best-effort cleanup on cancel.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    // Keep autoDispose recorder alive for the lifetime of the composer.
    ref.watch(voiceMessageRecorderProvider);
    final hasText = widget.controller.text.trim().isNotEmpty;
    final isEditing = widget.editingMessage != null;
    final replying = widget.replyingTo;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        border: Border(
          top: BorderSide(color: colors.textSecondary.withValues(alpha: 0.14)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isEditing)
              ChatComposerContextBar(
                key: const Key('composer-editing-banner'),
                icon: Icons.edit_rounded,
                title: l10n.chatEditingMessage,
                subtitle: widget.editingMessage!.text,
                onCancel: widget.onCancelEdit,
              )
            else if (replying != null)
              ChatComposerContextBar(
                key: const Key('composer-reply-banner'),
                icon: Icons.reply_rounded,
                title: l10n.chatReplyingTo(
                  widget.replyingSenderName ?? l10n.chatMessageAnonymizedAuthor,
                ),
                subtitle: buildMessageSnippet(replying, l10n),
                onCancel: widget.onCancelReply,
              ),
            if (_showEmojiTray && !_isRecording)
              ChatComposerEmojiTray(onEmojiSelected: _insertEmoji),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.sm,
                vertical: KafuSpacing.xs,
              ),
              child: _isRecording
                  ? ChatVoiceRecordingBar(
                      elapsed: _recordingElapsed,
                      onCancel: () => unawaited(_cancelVoiceRecording()),
                      onStopAndSend: () =>
                          unawaited(_stopAndSendVoiceRecording()),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        if (!isEditing)
                          IconButton(
                            key: const Key('chat-attach-button'),
                            tooltip: l10n.chatAttachMediaAction,
                            constraints: const BoxConstraints(
                              minWidth: AppConstants.minTouchTargetSize,
                              minHeight: AppConstants.minTouchTargetSize,
                            ),
                            icon: _isBusyMedia
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    Icons.add_circle_outline_rounded,
                                    color: colors.textSecondary,
                                  ),
                            onPressed: _isBusyMedia
                                ? null
                                : () => unawaited(_showAttachmentMenu()),
                          ),
                        IconButton(
                          key: const Key('chat-emoji-toggle-button'),
                          tooltip: l10n.chatMessageReactAction,
                          constraints: const BoxConstraints(
                            minWidth: AppConstants.minTouchTargetSize,
                            minHeight: AppConstants.minTouchTargetSize,
                          ),
                          icon: Icon(
                            _showEmojiTray
                                ? Icons.keyboard_rounded
                                : Icons.emoji_emotions_outlined,
                            color: _showEmojiTray
                                ? colors.accent
                                : colors.textSecondary,
                          ),
                          onPressed: () =>
                              setState(() => _showEmojiTray = !_showEmojiTray),
                        ),
                        Expanded(
                          child: TextField(
                            key: const Key('chat-message-input'),
                            controller: widget.controller,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: AppConstants.maxChatMessageLength,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => unawaited(_submitText()),
                            decoration: InputDecoration(
                              hintText: l10n.chatMessageInputHint,
                              counterText: '',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: KafuSpacing.sm + 4,
                                vertical: KafuSpacing.sm + 4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: KafuSpacing.xs),
                        if (hasText || isEditing)
                          IconButton(
                            key: const Key('chat-send-button'),
                            tooltip: isEditing
                                ? l10n.commonSave
                                : l10n.chatSendAction,
                            constraints: const BoxConstraints(
                              minWidth: AppConstants.minTouchTargetSize,
                              minHeight: AppConstants.minTouchTargetSize,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: colors.accent,
                              foregroundColor: colors.backgroundPrimary,
                            ),
                            icon: Icon(
                              isEditing
                                  ? Icons.check_rounded
                                  : Icons.send_rounded,
                            ),
                            onPressed: hasText
                                ? () => unawaited(_submitText())
                                : null,
                          )
                        else
                          IconButton(
                            key: const Key('chat-record-voice-button'),
                            tooltip: l10n.chatRecordVoiceAction,
                            constraints: const BoxConstraints(
                              minWidth: AppConstants.minTouchTargetSize,
                              minHeight: AppConstants.minTouchTargetSize,
                            ),
                            icon: Icon(Icons.mic_rounded, color: colors.accent),
                            onPressed: _isBusyMedia
                                ? null
                                : () => unawaited(_startVoiceRecording()),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
