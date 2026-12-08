import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/repository.dart';
import 'data/store.dart';
import 'ui/home_screen.dart';
import 'ui/scope.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the phone will not give the app storage, it still grades; the home
  // screen says nothing can be kept rather than the app refusing to start.
  Repository repository;
  try {
    repository = Repository(await SharedPreferences.getInstance());
  } on Exception {
    repository = Repository.unavailable();
  }
  runApp(GraderApp(store: GraderStore(repository)));
}

class GraderApp extends StatefulWidget {
  const GraderApp({required this.store, super.key});

  final GraderStore store;

  @override
  State<GraderApp> createState() => _GraderAppState();
}

class _GraderAppState extends State<GraderApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Produce Grader',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
