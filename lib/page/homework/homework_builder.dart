// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/repository/homework_runtime.dart';

class HomeworkBuilder extends StatefulWidget {
  final Widget Function(BuildContext, HomeworkController) builder;
  const HomeworkBuilder({super.key, required this.builder});
  @override
  State<HomeworkBuilder> createState() => _HomeworkBuilderState();
}

class _HomeworkBuilderState extends State<HomeworkBuilder>
    with WidgetsBindingObserver {
  late Future<HomeworkController> _future = HomeworkRuntime.open();
  String _scope = HomeworkRuntime.currentScope;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {
          if (_scope != HomeworkRuntime.currentScope) {
            _scope = HomeworkRuntime.currentScope;
            _future = HomeworkRuntime.open();
          }
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {
        _scope = HomeworkRuntime.currentScope;
        _future = HomeworkRuntime.open();
      });
      unawaited(
        _future
            .then((controller) => controller.rescheduleReminders())
            .catchError((Object _) {}),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HomeworkController>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Text(context.t.homework.cacheReadError);
      if (snapshot.connectionState != ConnectionState.done ||
          !snapshot.hasData ||
          !snapshot.data!.isActive) {
        return const Center(child: CircularProgressIndicator());
      }
      final controller = snapshot.data!;
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) => widget.builder(context, controller),
      );
    },
  );
}
