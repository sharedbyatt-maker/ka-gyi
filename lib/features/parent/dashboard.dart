import 'premium.dart';
import 'report.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../data/progress.dart';
import '../../core/paper.dart';

Future<void> parents(BuildContext context, Progress p) async {
  p.voice.stop();
  final a = Random.secure().nextInt(70) + 19, b = Random.secure().nextInt(30) + 12;
  bool wrong = false;
  String answer = '';
  final pass = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
            void check() {
              if (int.tryParse(answer) == a + b) {
                Navigator.pop(ctx, true);
              } else {
                refresh(() => wrong = true);
              }
            }

            return AlertDialog(
                scrollable: true,
                title: Text(p.t('မိဘများအတွက်', 'For parents')),
                content: TextField(
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    onChanged: (s) => answer = s,
                    onSubmitted: (_) => check(),
                    decoration: InputDecoration(
                        labelText: '$a + $b = ?',
                        errorText:
                            wrong ? p.t('ပြန်ဖြေကြည့်ပါ', 'Try again') : null)),
                actions: [
                  FilledButton(
                      onPressed: check, child: Text(p.t('ဖွင့်မယ်', 'Open')))
                ]);
          }));
  if (pass != true || !context.mounted) return;
  await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => ListenableBuilder(
          listenable: p,
          builder: (_, __) => SafeArea(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                        title: Text(p.t('မိဘများအတွက်', 'Parents'),
                            style: title(24)),
                        subtitle: Text(
                            '${p.t("ပြီးစီးမှု", "Completed")}  ${p.completed.length}/33   •   ${p.t("ရမှတ်", "Quiz")}  ${p.quizScore}'),
                        trailing: IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close))),
                    PremiumPanel(p),
                    SwitchListTile(
                        value: p.soundEnabled,
                        onChanged: p.sound,
                        title: Text(p.t('သင်ကြားသံနှင့် အသံများ', 'Voice and sounds'))),
                    SwitchListTile(
                        value: p.locale == 'en',
                        onChanged: p.language,
                        title: const Text('မြန်မာ / English'),
                        subtitle: Text(p.t('မြန်မာ', 'English'))),
                    Report(p),
                    FamilyPanel(p),
                  ])))));
}
