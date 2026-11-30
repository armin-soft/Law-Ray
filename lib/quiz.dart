import 'dart:async';
import 'dart:convert';
import 'adaptive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'main.dart'
    show green, muted, border, background, InfoBox, readAloud, showSettings;
import 'models.dart';
import 'providers.dart';
import 'study_provider.dart';
import 'study_ui.dart' show studyAction;
import 'exam_draft.dart';
import 'exam_session_provider.dart';
import 'package:share_plus/share_plus.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.exam,
    required this.data,
    this.questionOverride,
    this.resumeDraft,
  });
  final List<Question>? questionOverride;
  final ExamDraft? resumeDraft;
  final Exam exam;
  final Content data;
  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen>
    with WidgetsBindingObserver {
  late List<Question> questions;
  late DateTime deadline;
  late Exam _exam;
  ExamDraft? _draft;
  bool _ready = false,
      _preparing = false,
      _saving = false,
      _saveError = false,
      _finishError = false,
      _leaving = false,
      _choosingPrevious = false;
  String? _loadError;
  late int remaining;
  Timer? _clock;
  Timer? _advance;
  final FocusNode _keyboardFocus = FocusNode(debugLabel: 'quiz-keyboard');
  final FocusNode _questionFocus = FocusNode(debugLabel: 'question-heading');
  int index = 0;
  int? selected;
  bool _locked = false;
  bool _finished = false;
  bool _confirming = false;
  bool _settingsOpen = false;

  @override
  void initState() {
    super.initState();
    _exam = widget.exam;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prepare();
    });
  }

  Future<void> _prepare() async {
    if (_preparing) return;
    _preparing = true;
    if (mounted) setState(() => _loadError = null);
    try {
      final controller = ref.read(activeExamProvider.notifier);
      var draft = ref.read(activeExamProvider);
      if (widget.resumeDraft != null) {
        if (draft?.sessionId != widget.resumeDraft!.sessionId) {
          final existing = ref
              .read(preferencesControllerProvider)
              .history
              .where((r) => r.sessionId == widget.resumeDraft!.sessionId)
              .firstOrNull;
          if (existing != null && mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ResultScreen(result: existing, data: widget.data),
              ),
            );
            return;
          }
          throw StateError('آزمون ناتمام در دسترس نیست.');
        }
      } else if (draft != null) {
        final previous = draft;
        setState(() => _choosingPrevious = true);
        final action = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: const Text('یک آزمون ناتمام دارید'),
            content: Text(
              '${previous.exam.title}\nبرای شروع آزمون تازه، آزمون قبلی با پاسخ های ثبت شده به پایان میرسد. زمان آزمون قبلی متوقف نشده است.',
              style: const TextStyle(height: 2),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, 'back'),
                child: const Text('بازگشت'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, 'resume'),
                child: const Text('ادامه آزمون قبلی'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, 'new'),
                child: const Text('پایان قبلی و شروع تازه'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        setState(() => _choosingPrevious = false);
        if (action == null || action == 'back') {
          Navigator.pop(context);
          return;
        }
        if (action == 'new') {
          await controller.complete(previous);
          draft = null;
        }
      }
      if (draft == null) {
        draft = await controller.begin(
          widget.exam,
          widget.questionOverride ?? widget.data.forExam(widget.exam),
        );
      } else {
        await controller.save(draft);
      }
      if (!mounted) return;
      _draft = draft;
      _exam = draft.exam;
      questions = draft.questions;
      deadline = draft.deadline;
      index = draft.cursor.clamp(0, questions.length - 1).toInt();
      selected = null;
      _locked = false;
      remaining = draft.remaining(_now());
      setState(() => _ready = true);
      if (draft.allAnswered || remaining <= 0 || draft.finishingAt != null) {
        _finish();
        return;
      }
      _clock?.cancel();
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _questionFocus.requestFocus();
          _readQuestion();
        }
      });
    } on Object {
      if (mounted)
        setState(
          () => _loadError =
              'آماده سازی یا بازیابی آزمون انجام نشد. اطلاعات قبلی را نگه داشتیم؛ دوباره تلاش کنید.',
        );
    } finally {
      _preparing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
    if (state == AppLifecycleState.paused) ref.read(speechProvider).stop();
  }

  DateTime _now() => ref.read(examNowProvider)();
  void _tick() {
    if (!mounted || !_ready || _finished) return;
    setState(() => remaining = _draft!.remaining(_now()));
    if (remaining <= 0) _finish();
  }

  Future<void> _readQuestion() async {
    if (!ref.read(preferencesControllerProvider).audio || _finished) return;
    final q = questions[index];
    await readAloud(
      context,
      ref,
      '${q.text}. ${List.generate(4, (i) => 'گزینه ${fa(i + 1)}، ${q.options[i]}').join('. ')}',
    );
  }

  void _choose(int option) {
    if (!_ready ||
        _locked ||
        _finished ||
        _confirming ||
        _settingsOpen ||
        _saving ||
        _saveError)
      return;
    final now = _now();
    if (!now.isBefore(deadline)) {
      _finish();
      return;
    }
    _locked = true;
    if (ref.read(studyProvider).haptics) HapticFeedback.selectionClick();
    _draft = _draft!.withAnswer(option, now);
    setState(() => selected = option);
    ref.read(speechProvider).stop();
    _persistAnswer();
  }

  Future<void> _persistAnswer() async {
    if (_saving || _finished) return;
    _saving = true;
    try {
      await ref.read(activeExamProvider.notifier).save(_draft!);
    } on Object {
      if (mounted && !_finished) setState(() => _saveError = true);
      return;
    } finally {
      _saving = false;
    }
    if (!mounted || _finished) return;
    setState(() => _saveError = false);
    if (selected == null) return;
    if (ref.read(preferencesControllerProvider).audio) {
      _speakAnswerAndAdvance(questions[index]);
    } else {
      _advance = Timer(const Duration(milliseconds: 1400), _next);
    }
  }

  Future<void> _speakAnswerAndAdvance(Question q) async {
    final speech = ref.read(speechProvider);
    await Future.wait([
      speech
          .speak('پاسخ صحیح گزینه ${fa(q.answer + 1)}. ${q.options[q.answer]}')
          .timeout(const Duration(seconds: 30), onTimeout: () => false),
      Future<void>.delayed(const Duration(milliseconds: 1400)),
    ]);
    if (mounted && !_finished) _next();
  }

  void _next() {
    if (!mounted || _finished || _saving || _saveError) return;
    if (_confirming || _settingsOpen) {
      _advance = Timer(const Duration(milliseconds: 200), _next);
      return;
    }
    if (index + 1 >= questions.length) {
      _finish();
      return;
    }
    setState(() {
      index++;
      selected = null;
      _locked = false;
    });
    _questionFocus.requestFocus();
    _readQuestion();
  }

  Future<void> _finish() async {
    if (_finished || !mounted || _draft == null) return;
    _finished = true;
    _clock?.cancel();
    _advance?.cancel();
    ref.read(speechProvider).stop();
    if (_settingsOpen) {
      Navigator.of(context).pop();
      _settingsOpen = false;
    }
    if (_confirming) {
      Navigator.of(context).pop();
      _confirming = false;
    }
    setState(() => _finishError = false);
    try {
      final result = await ref
          .read(activeExamProvider.notifier)
          .complete(_draft!);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(result: result, data: widget.data),
        ),
      );
    } on Object {
      if (mounted) setState(() => _finishError = true);
    }
  }

  Future<void> _leave() async {
    setState(() {
      _finished = true;
      _leaving = true;
    });
    _clock?.cancel();
    _advance?.cancel();
    ref.read(speechProvider).stop();
    try {
      await ref.read(activeExamProvider.notifier).save(_draft!);
      // Rebuild without PopScope before popping the retained quiz route.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    } on Object {
      if (!mounted) return;
      setState(() {
        _finished = false;
        _leaving = false;
        _saveError = true;
      });
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _tick();
    }
  }

  Future<void> _askExit() async {
    if (_finished || _confirming || !_ready) return;
    _confirming = true;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('خروج از آزمون'),
        content: const Text(
          'با نگهداری آزمون، پاسخ ها برای ادامه بعدی ذخیره میشوند، اما زمان همچنان میگذرد. با پایان دادن، سوالات باقی مانده بدون پاسخ در کارنامه ثبت میشوند.',
          style: TextStyle(height: 2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, 'stay'),
            child: const Text('ادامه آزمون'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'leave'),
            child: const Text('نگهداری و خروج'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'finish'),
            child: const Text('پایان و کارنامه'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (!mounted || _finished) return;
    if (action == 'finish')
      _finish();
    else if (action == 'leave')
      _leave();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _confirming) return KeyEventResult.ignored;
    final logical = event.logicalKey;
    const keys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    const numpad = [
      LogicalKeyboardKey.numpad1,
      LogicalKeyboardKey.numpad2,
      LogicalKeyboardKey.numpad3,
      LogicalKeyboardKey.numpad4,
    ];
    var answer = keys.indexOf(logical);
    if (answer < 0) answer = numpad.indexOf(logical);
    if (answer < 0 && event.character != null)
      answer = ['۱', '۲', '۳', '۴'].indexOf(event.character!);
    if (answer >= 0) {
      _choose(answer);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _advance?.cancel();
    _keyboardFocus.dispose();
    _questionFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _finished) {
      final failed = _loadError != null || _finishError;
      return PopScope(
        canPop: failed || _leaving,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: failed || _leaving,
            title: Text(_exam.title),
          ),
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!failed && !_choosingPrevious)
                      const CircularProgressIndicator(),
                    const SizedBox(height: 20),
                    Text(
                      _finishError
                          ? 'ثبت نهایی انجام نشد. برای جلوگیری از ثبت تکراری، همین جلسه را دوباره ثبت کنید.'
                          : _loadError ??
                                (_finished
                                    ? (_leaving
                                          ? 'در حال نگهداری آزمون...'
                                          : 'در حال ثبت کارنامه...')
                                    : 'در حال آماده سازی آزمون...'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 2),
                    ),
                    if (failed)
                      FilledButton(
                        onPressed: () {
                          if (_finishError) {
                            _finished = false;
                            _finish();
                          } else {
                            _prepare();
                          }
                        },
                        child: const Text('تلاش دوباره'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final q = questions[index];
    final answered = selected != null;
    return PopScope(
      canPop: _finished,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _askExit();
      },
      child: Focus(
        focusNode: _keyboardFocus,
        onKeyEvent: _onKey,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(_exam.title, style: const TextStyle(fontSize: 17)),
            actions: [
              IconButton(
                tooltip: 'خروج از آزمون',
                onPressed: _askExit,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_saveError)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            children: [
                              const InfoBox(
                                'ذخیره پاسخ انجام نشد. تا ذخیره موفق، سوال عوض نمیشود؛ زمان آزمون همچنان میگذرد.',
                              ),
                              TextButton(
                                onPressed: _persistAnswer,
                                child: const Text('ذخیره دوباره'),
                              ),
                            ],
                          ),
                        ),
                      AdaptivePair(
                        primary: Semantics(
                          label:
                              'زمان باقی مانده ${fa(remaining ~/ 60)} دقیقه و ${fa(remaining % 60)} ثانیه',
                          child: Text(
                            '${fa(remaining ~/ 60)}:${fa((remaining % 60).toString().padLeft(2, '0'))}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 25,
                              color: remaining < 30
                                  ? const Color(0xFFBA7459)
                                  : green,
                            ),
                          ),
                        ),
                        secondary: Text(
                          'سوال ${fa(index + 1)} از ${fa(questions.length)}',
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        minimumWidth: 300,
                        spacing: 4,
                      ),
                      const SizedBox(height: 15),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: index / questions.length,
                          minHeight: 6,
                          color: const Color(0xFF8BA575),
                          backgroundColor: const Color(0xFFE9EFE0),
                        ),
                      ),
                      const SizedBox(height: 25),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(23),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      q.subject,
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'خواندن سوال و گزینه ها',
                                    icon: const Icon(Icons.volume_up_outlined),
                                    onPressed: () => readAloud(
                                      context,
                                      ref,
                                      '${q.text}. ${List.generate(4, (i) => 'گزینه ${fa(i + 1)}، ${q.options[i]}').join('. ')}',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Focus(
                                focusNode: _questionFocus,
                                child: Semantics(
                                  header: true,
                                  liveRegion: true,
                                  child: Text(
                                    q.text,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      height: 2.2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 25),
                              for (var i = 0; i < 4; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 13),
                                  child: Semantics(
                                    label:
                                        'گزینه ${fa(i + 1)}، ${q.options[i]}${answered && i == q.answer ? '، پاسخ صحیح' : ''}',
                                    button: true,
                                    enabled: !answered,
                                    onTap: answered ? null : () => _choose(i),
                                    excludeSemantics: true,
                                    child: OutlinedButton(
                                      onPressed: answered
                                          ? null
                                          : () => _choose(i),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                          vertical: 16,
                                        ),
                                        backgroundColor:
                                            answered && i == q.answer
                                            ? const Color(0xFFEFF7E8)
                                            : answered && selected == i
                                            ? const Color(0xFFFCF0E9)
                                            : Colors.white,
                                        disabledForegroundColor:
                                            answered && i == q.answer
                                            ? green
                                            : answered && selected == i
                                            ? const Color(0xFFB57860)
                                            : muted,
                                        side: BorderSide(
                                          color: answered && i == q.answer
                                              ? const Color(0xFF8DB476)
                                              : answered && selected == i
                                              ? const Color(0xFFD6A48D)
                                              : border,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 29,
                                            height: 29,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: background,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(fa(i + 1)),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Text(
                                              q.options[i],
                                              style: const TextStyle(
                                                fontSize: 13,
                                                height: 2,
                                              ),
                                            ),
                                          ),
                                          if (answered && i == q.answer)
                                            const Icon(
                                              Icons.check_circle_outline,
                                              color: green,
                                              size: 21,
                                            ),
                                          if (answered &&
                                              selected == i &&
                                              i != q.answer)
                                            const Icon(
                                              Icons.close,
                                              color: Color(0xFFB57860),
                                              size: 21,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  answered
                                      ? 'پاسخ صحیح: گزینه ${fa(q.answer + 1)}. ${q.options[q.answer]}\nدر حال رفتن به سوال بعد...'
                                      : 'با لمس گزینه یا کلیدهای ۱ تا ۴ پاسخ دهید.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 2,
                                    color: answered ? green : muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextButton.icon(
                        onPressed: () async {
                          _settingsOpen = true;
                          await showSettings(context);
                          _settingsOpen = false;
                        },
                        icon: const Icon(Icons.accessibility_new, size: 18),
                        label: const Text(
                          'خواندن خودکار و دسترس پذیری',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key, required this.result, required this.data});
  final ExamResult result;
  final Content data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentKeys = data.questions
        .map((q) => jsonEncode(q.toJson()))
        .toSet();
    final canRetry = result.questions.every(
      (q) => currentKeys.contains(jsonEncode(q.toJson())),
    );
    final original =
        data.exams.where((e) => e.id == result.examId).firstOrNull ??
        Exam(
          id: result.examId,
          title: result.title,
          subtitle: 'مرور آموخته ها',
          subject: 'همه',
          level: 'مرور',
          minutes: result.total.clamp(1, 180).toInt(),
          color: 'green',
          icon: 'Scale',
        );
    return Scaffold(
      appBar: AppBar(
        title: const Text('کارنامه آزمون'),
        actions: [
          IconButton(
            tooltip: 'اشتراک کارنامه',
            onPressed: () => studyAction(context, () async {
              await SharePlus.instance.share(
                ShareParams(
                  text:
                      '${result.title}\nدرصد پاسخ صحیح: ${fa(result.percentText)}٪\nپاسخ صحیح: ${fa(result.correct)} از ${fa(result.total)} سوال\nپرتوی قانون • کارنامه آموزشی بدون نمره منفی',
                ),
              );
            }),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: 'توقف خواندن',
            icon: const Icon(Icons.stop_circle_outlined),
            onPressed: () => ref.read(speechProvider).stop(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFF7F0DC),
                            ),
                            child: const Icon(
                              Icons.emoji_events_outlined,
                              color: Color(0xFFB6A063),
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 23),
                          const Text(
                            'یک قدم دیگر رو به جلو',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                          const SizedBox(height: 9),
                          const Text(
                            'آزمون شما به پایان رسید!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            result.title,
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                          Semantics(
                            label:
                                'درصد پاسخ های صحیح ${fa(result.percentText)} درصد',
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${fa(result.percentText)}٪',
                                style: const TextStyle(
                                  fontSize: 70,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF70935A),
                                ),
                              ),
                            ),
                          ),
                          const Text(
                            'درصد پاسخ های صحیح',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                          const SizedBox(height: 25),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 24,
                            runSpacing: 16,
                            children: [
                              _resultStat('پاسخ صحیح', result.correct),
                              _resultStat(
                                'پاسخ نادرست',
                                result.answers.length - result.correct,
                              ),
                              _resultStat(
                                'بدون پاسخ',
                                result.total - result.answers.length,
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: !canRetry
                                    ? null
                                    : () => Navigator.pushReplacement(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) => QuizScreen(
                                            exam: original,
                                            data: data,
                                            questionOverride: result.questions,
                                          ),
                                        ),
                                      ),
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('تلاش دوباره'),
                              ),
                              OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('بازگشت به یادگیری'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'کلید سوالات و پاسخ تشریحی',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () => readAloud(
                      context,
                      ref,
                      'درصد آزمون شما ${fa(result.percentText)} درصد. ' +
                          result.questions
                              .map(
                                (q) =>
                                    '${q.text}. پاسخ صحیح ${q.options[q.answer]}. ${q.explanation}',
                              )
                              .join('. '),
                    ),
                    icon: const Icon(Icons.volume_up_outlined),
                    label: const Text('خواندن کارنامه و کلید سوالات'),
                  ),
                  for (var i = 0; i < result.questions.length; i++)
                    _answerCard(context, ref, result.questions[i], i),
                  const SizedBox(height: 15),
                  const InfoBox(
                    'فرمول: تعداد پاسخ صحیح تقسیم بر کل سوالات، ضرب در صد. بدون پاسخ در مخرج حساب میشود؛ نمره منفی اعمال نمیشود. درصد تا دو رقم اعشار گرد میشود.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultStat(String label, int value) => Column(
    children: [
      Text(fa(value), style: const TextStyle(fontSize: 25, color: green)),
      const SizedBox(height: 5),
      Text(label, style: const TextStyle(color: muted, fontSize: 10)),
    ],
  );
  Widget _answerCard(BuildContext context, WidgetRef ref, Question q, int i) {
    final a = result.answers.where((a) => a.questionId == q.id).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    a?.selected == q.answer
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                    color: a?.selected == q.answer
                        ? green
                        : const Color(0xFFBE8D73),
                    size: 23,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${fa(i + 1)}. ${q.text}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        height: 2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                'ارجاع منبع: ${q.citation.isEmpty ? 'در این کارنامه ثبت نشده' : q.citation}',
                style: const TextStyle(fontSize: 11, height: 2),
              ),
              if (q.sourceUrl.isNotEmpty)
                SelectableText(
                  q.sourceUrl,
                  style: const TextStyle(fontSize: 11),
                ),
              const SizedBox(height: 15),
              Text(
                'پاسخ صحیح: ${q.options[q.answer]}',
                style: const TextStyle(color: green, fontSize: 12, height: 2),
              ),
              const SizedBox(height: 8),
              Text(
                'پاسخ شما: ${a == null ? 'بدون پاسخ' : q.options[a.selected]}',
                style: const TextStyle(color: muted, fontSize: 11, height: 2),
              ),
              const SizedBox(height: 12),
              InfoBox(q.explanation),
              TextButton.icon(
                onPressed: () => readAloud(
                  context,
                  ref,
                  '${q.text}. پاسخ صحیح ${q.options[q.answer]}. ${q.explanation}',
                ),
                icon: const Icon(Icons.volume_up_outlined, size: 18),
                label: const Text(
                  'خواندن پاسخ',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
