import 'dart:async';

import 'package:flutter/material.dart';

class StudentBreathingScreen extends StatefulWidget {
  const StudentBreathingScreen(
      {super.key, required this.onBack, required this.active});

  final VoidCallback onBack;
  final bool active;

  @override
  State<StudentBreathingScreen> createState() => _StudentBreathingScreenState();
}

class _StudentBreathingScreenState extends State<StudentBreathingScreen>
    with WidgetsBindingObserver {
  static const _stages = [
    ('Inhale', 'Breathe in slowly', Color(0xFF41F54E)),
    ('Hold', 'Pause comfortably', Color(0xFF7954FF)),
    ('Exhale', 'Breathe out gently', Color(0xFFFFB04F)),
  ];
  final _clock = Stopwatch();
  Timer? _timer;
  int _seconds = 0;
  bool _running = false;
  bool get _complete => _seconds >= 120;
  int get _stage => (_seconds ~/ 4) % 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant StudentBreathingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) _pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _pause() {
    _clock.stop();
    _timer?.cancel();
    if (_running && mounted) setState(() => _running = false);
  }

  void _toggle() {
    if (_running) {
      _pause();
      return;
    }
    if (_complete) {
      _clock.reset();
      _offset = 0;
      _seconds = 0;
    }
    _clock.start();
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final seconds = (_offset + _clock.elapsed.inSeconds).clamp(0, 120);
      if (seconds != _seconds) setState(() => _seconds = seconds);
      if (_complete) _pause();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = _complete
        ? 'Well done'
        : _running
            ? _stages[_stage].$1
            : _seconds == 0
                ? 'Ready'
                : 'Paused';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) widget.onBack();
      },
      child: SafeArea(
        bottom: false,
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            children: [
              Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back, size: 20),
                      label: const Text('Back'),
                      style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF14223B),
                          padding: EdgeInsets.zero))),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                    color: const Color(0xFF1469FF),
                    borderRadius: BorderRadius.circular(28)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Breathe with me',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                      const SizedBox(height: 8),
                      const Text('A gentle pause for your wellbeing.',
                          style: TextStyle(fontSize: 12, color: Colors.white)),
                      const SizedBox(height: 22),
                      Center(
                          child: LayoutBuilder(builder: (context, constraints) {
                        final scale =
                            MediaQuery.textScalerOf(context).scale(14) / 14;
                        final diameter =
                            (190 * scale).clamp(170.0, constraints.maxWidth);
                        return AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(seconds: 3),
                          width: diameter,
                          height: diameter,
                          padding:
                              EdgeInsets.all(_running && _stage != 2 ? 15 : 25),
                          decoration: const BoxDecoration(
                              color: Color(0xFFA6C8FF), shape: BoxShape.circle),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFFDCE8FF), width: 5)),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 23,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF14223B))),
                                  const SizedBox(height: 8),
                                  Text(
                                      _running
                                          ? '${4 - _seconds % 4} sec'
                                          : 'At your own pace',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: _running ? 16 : 10,
                                          color: Color(0xFF14223B))),
                                ]),
                          ),
                        );
                      })),
                      const SizedBox(height: 24),
                      Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Session',
                                      style: TextStyle(
                                          fontSize: 12, color: Colors.white70)),
                                  SizedBox(height: 5),
                                  Text('10 cycles · 2 min',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white)),
                                ]),
                            Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text('Progress',
                                      style: TextStyle(
                                          fontSize: 12, color: Colors.white70)),
                                  const SizedBox(height: 5),
                                  Text('${_seconds ~/ 12} / 10 cycles',
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white)),
                                ]),
                          ]),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                          value: _seconds / 120,
                          color: Colors.white,
                          backgroundColor: const Color(0xFF6DA2FF),
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(5)),
                    ]),
              ),
              const SizedBox(height: 20),
              const Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Text('Breathing stages',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF14223B))),
                    Text('10 cycles',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1469FF))),
                  ]),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final columns =
                    ((constraints.maxWidth + 10) / (85 * scale + 10))
                        .floor()
                        .clamp(1, 3);
                final width =
                    (constraints.maxWidth - 10 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(
                      3,
                      (index) => Container(
                            width: width,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: _stages[index].$3,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    width: 2,
                                    color: _running && _stage == index
                                        ? const Color(0xFF14223B)
                                        : Colors.transparent)),
                            child: DefaultTextStyle(
                                style: TextStyle(
                                    color: index == 1
                                        ? Colors.white
                                        : const Color(0xFF14223B),
                                    fontFamily: 'Inter'),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            CircleAvatar(
                                                radius: 13,
                                                backgroundColor: Colors.white,
                                                child: Text('0${index + 1}',
                                                    style: const TextStyle(
                                                        fontSize: 10,
                                                        color: Color(
                                                            0xFF14223B)))),
                                            const Text('4 sec',
                                                style: TextStyle(fontSize: 10)),
                                          ]),
                                      const SizedBox(height: 14),
                                      Text(_stages[index].$1,
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 8),
                                      Text(_stages[index].$2,
                                          style: const TextStyle(
                                              fontSize: 11, height: 1.6)),
                                    ])),
                          )),
                );
              }),
              const SizedBox(height: 14),
              Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20)),
                  child: const Row(children: [
                    CircleAvatar(
                        radius: 16,
                        backgroundColor: Color(0xFF41F54E),
                        child: Icon(Icons.favorite_border,
                            size: 18, color: Color(0xFF14223B))),
                    SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            'Breathe comfortably and skip holding if it feels uncomfortable.',
                            style: TextStyle(
                                fontSize: 11,
                                height: 1.6,
                                color: Color(0xFF7C8798)))),
                  ])),
              const SizedBox(height: 14),
              FilledButton(
                  onPressed: _toggle,
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1469FF),
                      minimumSize: const Size.fromHeight(52),
                      padding: const EdgeInsets.all(16)),
                  child: Text(
                      _complete
                          ? 'Begin again'
                          : _running
                              ? 'Pause exercise'
                              : _seconds > 0
                                  ? 'Resume exercise'
                                  : 'Begin exercise',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600))),
              if (_running && _stage == 1)
                TextButton(
                    onPressed: () {
                      _clock.stop();
                      final target = (_seconds ~/ 12) * 12 + 8;
                      // Keep accumulated timing consistent when skipping a hold.
                      _timer?.cancel();
                      setState(() {
                        _seconds = target;
                        _running = false;
                      });
                      _clock.reset();
                      _offset = target;
                      _toggle();
                    },
                    child: const Text('Skip hold')),
            ],
          ),
        )),
      ),
    );
  }

  int _offset = 0;
}
