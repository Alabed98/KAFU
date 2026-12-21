import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_form_body.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Create and edit form screen for group events (`EVT-1`, `EVT-2`, `EVT-4`,
/// `EVT-6` preview).
///
/// When [eventId] is `null`, the screen creates a new event; otherwise it
/// prefills and updates the existing event.
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({super.key, this.eventId});

  final String? eventId;

  bool get isEditMode => eventId != null && eventId!.isNotEmpty;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _budgetController = TextEditingController();
  final _descriptionController = TextEditingController();

  EventCategory _category = EventCategory.downtown;
  late DateTime _selectedLocalDateTime;
  String? _prefilledEventId;
  bool _isSubmitting = false;
  AppFailure? _failure;

  @override
  void initState() {
    super.initState();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _selectedLocalDateTime = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
      19,
      0,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _budgetController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(GroupEvent event) {
    if (_prefilledEventId == event.id) {
      return;
    }
    _prefilledEventId = event.id;
    _titleController.text = event.title;
    _locationController.text = event.location;
    _descriptionController.text = event.description;
    _budgetController.text = event.budgetCents != null
        ? formatBudgetCentsForInput(event.budgetCents!)
        : '';
    _category = event.category;
    _selectedLocalDateTime = event.localStartAt;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 5, 1, 1);
    final lastDate = DateTime(now.year + 5, 12, 31);
    final initial = _selectedLocalDateTime.isBefore(firstDate)
        ? firstDate
        : (_selectedLocalDateTime.isAfter(lastDate)
              ? lastDate
              : _selectedLocalDateTime);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedLocalDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedLocalDateTime.hour,
        _selectedLocalDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedLocalDateTime),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedLocalDateTime = DateTime(
        _selectedLocalDateTime.year,
        _selectedLocalDateTime.month,
        _selectedLocalDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  String? _validateBudget(String? raw) {
    final l10n = context.l10n;
    final parsed = parseBudgetEurosToCents(raw ?? '');
    if (parsed.isNegative) {
      return EventRepository.validateBudgetCents(-1);
    }
    if (!parsed.isValid) {
      return '${l10n.eventBudgetLabel}: ${l10n.eventBudgetHint}';
    }
    return EventRepository.validateBudgetCents(parsed.cents);
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    if (groupId == null || groupId.isEmpty || uid == null || uid.isEmpty) {
      setState(
        () => _failure = const UnauthorizedFailure(debugCode: 'no-session'),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _failure = null;
    });

    final budgetCents = parseBudgetEurosToCents(_budgetController.text).cents;
    final startAtUtc = _selectedLocalDateTime.toUtc();
    final title = _titleController.text.trim();
    final location = _locationController.text.trim();
    final description = _descriptionController.text.trim();

    try {
      final actions = ref.read(eventActionsProvider.notifier);
      if (widget.isEditMode) {
        final targetId = widget.eventId!;
        await actions.updateEvent(
          groupId: groupId,
          eventId: targetId,
          title: title,
          description: description,
          category: _category,
          startAt: startAtUtc,
          location: location,
          budgetCents: budgetCents,
        );
        if (!mounted) {
          return;
        }
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          if (router.canPop()) {
            router.pop();
          } else {
            router.go(AppRoutes.eventDetail(targetId));
          }
        }
      } else {
        final created = await actions.createEvent(
          groupId: groupId,
          title: title,
          description: description,
          category: _category,
          startAt: startAtUtc,
          location: location,
          budgetCents: budgetCents,
          createdBy: uid,
          createdByName: session.profile?.displayName ?? '',
        );
        if (!mounted) {
          return;
        }
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.go(AppRoutes.eventDetail(created.id));
        }
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _failure = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _failure = const UnknownFailure(debugCode: 'event-form-submit'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditMode ? l10n.eventEditTitle : l10n.eventCreateTitle,
        ),
      ),
      body: SafeArea(
        child: widget.isEditMode ? _buildEditBody() : _buildForm(),
      ),
    );
  }

  Widget _buildEditBody() {
    final l10n = context.l10n;
    final eventId = widget.eventId!;
    final eventAsync = ref.watch(eventStreamProvider(eventId));

    return AsyncStateView.fromAsyncValue<GroupEvent?>(
      value: eventAsync,
      isEmpty: (event) => event == null,
      emptyIcon: Icons.event_busy_outlined,
      emptyTitle: l10n.commonEmptyTitle,
      emptySubtitle: l10n.commonEmptySubtitle,
      onRetry: () => ref.invalidate(eventStreamProvider(eventId)),
      dataBuilder: (context, event) {
        _prefillIfNeeded(event!);
        return _buildForm();
      },
    );
  }

  Widget _buildForm() {
    return EventFormBody(
      formKey: _formKey,
      titleController: _titleController,
      locationController: _locationController,
      budgetController: _budgetController,
      descriptionController: _descriptionController,
      category: _category,
      localDateTime: _selectedLocalDateTime,
      isSubmitting: _isSubmitting,
      failure: _failure,
      validateBudget: _validateBudget,
      onCategorySelected: (category) => setState(() => _category = category),
      onPickDate: _pickDate,
      onPickTime: _pickTime,
      onSubmit: _submit,
    );
  }
}
