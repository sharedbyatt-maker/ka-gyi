import 'dart:async';
import 'package:flutter/material.dart';
import 'core/paper.dart';
import 'data/progress.dart';
import 'features/map/world_map.dart';
import 'features/parent/dashboard.dart';
import 'features/quiz/quiz.dart';
import 'features/stickers/album.dart';
import 'features/tracing/lesson.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p=await Progress.load();
  try{await p.access.init();}catch(_){p.access.message='setup';}
  runApp(KaGyiApp(p));
  unawaited(p.access.refresh());
}

class KaGyiApp extends StatelessWidget {
  final Progress progress;
  const KaGyiApp(this.progress, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Ka Gyi',
      theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Padauk',
          fontFamilyFallback: const ['Noto Color Emoji', 'Apple Color Emoji'],
          scaffoldBackgroundColor: cream,
          colorScheme: ColorScheme.fromSeed(
              seedColor: teal,
              surface: paper,
              primary: const Color(0xFF1C756A),
              onSurface: ink)),
      home: ListenableBuilder(listenable:progress,builder:(_,__) =>
        _Shell(progress,key:ValueKey(progress.generation))));
}

class _Shell extends StatefulWidget {
  final Progress p;
  const _Shell(this.p,{super.key});
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with WidgetsBindingObserver {
  Timer? midnight;
  void refreshDate() {
    midnight?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day+1);
    midnight = Timer(tomorrow.difference(now), refreshDate);
    setState(() {});
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshDate();
    p.say('welcome');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshDate();
      unawaited(p.access.refresh());
    }
    p.voice.foreground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    midnight?.cancel();
    widget.p.voice.stop();
    super.dispose();
  }

  Progress get p => widget.p;
  int tab = 0;
  bool practiced = false;
  late Letter lesson = p.recommended;
  Future<void> open(Letter l) async {
    p.voice.stop();
    if (p.locked(l)) {
      await parents(context, p);
      if (!mounted || p.locked(l)) return;
    }
    setState(() {
      practiced = true;
      lesson = l;
      tab = 1;
    });
  }

  void select(int i) => setState(() {
        if (i == tab) return;
        p.voice.stop();
        if (i == 3 && p.completed.isNotEmpty) p.say('album');
        if (i == 1 && p.locked(lesson)) lesson = p.recommended;
        if (i == 1) practiced = true;
        tab = i;
      });
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: p,
      builder: (_, __) {
        final names = [
          p.t('ပင်မ', 'Home'),
          p.t('လေ့ကျင့်ရန်', 'Practice'),
          p.t('ကစားမယ်', 'Play'),
          p.t('ဆုလာဘ်', 'Stickers')
        ];
        return Scaffold(
            appBar: AppBar(
                backgroundColor: cream,
                scrolledUnderElevation: 0,
                leadingWidth: 64,
                leading: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset('assets/images/app_icon.jpg',
                            fit: BoxFit.cover))),
                titleSpacing: 4,
                title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ka Gyi', style: title(21)),
                      Text('ကကြီး • မြန်မာစာ', style: title(13, soft))
                    ]),
                actions: [
                  IconButton(
                      tooltip: names.last,
                      onPressed: () => select(3),
                      icon: const Icon(Icons.auto_awesome_rounded,
                          color: orange)),
                  IconButton(
                      tooltip: p.t('မိဘများအတွက်', 'Parents'),
                      onPressed: () => parents(context, p),
                      icon: const Icon(Icons.settings_rounded, color: soft))
                ]),
            body: SafeArea(
                child: Center(
                    child: ConstrainedBox(
                        constraints:
                            BoxConstraints(maxWidth: tab == 1 ? 1120 : 680),
                        child: Stack(children: [
                          if (practiced && !p.locked(lesson))
                            Offstage(
                              offstage: tab != 1,
                              child: TickerMode(
                                enabled: tab == 1,
                                child: Lesson(p, lesson, open,
                                    active: tab == 1,
                                    onHome: () => select(0),
                                    key: ValueKey(lesson.id)),
                              ),
                            ),
                          if (tab != 1 || p.locked(lesson))
                            switch (tab) {
                              2 => Quiz(p, key: ValueKey(p.unlockedAll)),
                              3 => Album(p, open),
                              _ => WorldMap(p, open, onQuiz: () => select(2)),
                            }
                        ])))),
            bottomNavigationBar: NavigationBar(
                height: 70,
                selectedIndex: tab,
                onDestinationSelected: select,
                backgroundColor: paper,
                indicatorColor: amber,
                destinations: [
                  for (int i = 0; i < 4; i++)
                    NavigationDestination(
                        icon: Icon(
                            [
                              Icons.home_rounded,
                              Icons.edit_rounded,
                              Icons.sports_esports_rounded,
                              Icons.stars_rounded
                            ][i],
                            color: i == tab ? ink : soft),
                        label: names[i])
                ]));
      });
}
