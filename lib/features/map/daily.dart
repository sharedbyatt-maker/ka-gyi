import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';

class Daily extends StatelessWidget {
  final Progress p;
  final ValueChanged<Letter> open;
  final VoidCallback? onQuiz;
  const Daily(this.p,this.open,this.onQuiz,{super.key});

  @override
  Widget build(BuildContext context) {
    final plan = p.recommendations;
    final next = plan.first;
    final data = p.learning;
    final day = data.daily;
    final review = plan.where((l)=>data.priority(l.id,p.stars(l))>=4).take(3);
    final reason = switch (data.priority(next.id,p.stars(next))) {
      5 => p.t('နည်းနည်း ထပ်လေ့ကျင့်ရအောင်','A little more practice'),
      4 => p.t('ပြန်နွှေးဖို့ အချိန်တန်ပြီ','Time for a review'),
      3 => p.t('ဗျည်းအသစ် ရေးကြစို့','Try a new letter'),
      _ => p.t('ထပ်ရေးကြည့်မယ်','Keep practising'),
    };
    final written = min(day.written.length,2);
    final rounds = min(day.rounds,3);
    final quizNext = written == 2 && rounds < 3 && onQuiz != null;
    Widget action(bool quiz) => FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: quiz == quizNext ? ink : cream,
        foregroundColor: quiz == quizNext ? paper : ink),
      icon: Icon(quiz ? Icons.interests_rounded : Icons.edit_rounded),
      onPressed: quiz ? onQuiz : () => open(next),
      label: Text(quiz ? '${p.t("ဉာဏ်စမ်း","Quiz")}  ·  $rounds/3 ${rounds==3?"✓":""}'
        : '${next.name}  ·  ${p.t("ရေးမယ်","Write")} $written/2 ${written==2?"✓":""}',
        style:title(17,quiz == quizNext ? paper : ink)));
    return Container(decoration: card(),padding:const EdgeInsets.all(14),
      child:Column(children:[
        Row(children:[
          tiger(68,celebrate:day.done),
          const SizedBox(width:10),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(day.done ? p.t('ဒီနေ့ တာဝန်ကျေပြီ!','Mission complete!') : p.t('ဒီနေ့ရဲ့ ပန်းတိုင်','Today’s mission'),style:title(21)),
            Text('${p.completed.length}/33  ${p.t("ဗျည်း","Consonants")}',style:title(15)),
            const SizedBox(height:6),
            LinearProgressIndicator(value:(written+rounds)/5,minHeight:9,
              borderRadius:BorderRadius.circular(8),backgroundColor:border,color:day.done?teal:orange),
          ])),
        ]),
        const SizedBox(height:12),
        Text(quizNext ? p.t("ဉာဏ်စမ်း ဖြေကြစို့","Ready for a quiz?") : reason,style:title(16)),
        const SizedBox(height:6),
        action(false),
        const SizedBox(height:6),
        action(true),
        if(review.isNotEmpty) ...[
          const Divider(height:22,color:border),
          Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
            Text(p.t('ပြန်နွှေးရန်','Review'),style:title(16)),
            for(final l in review) ActionChip(backgroundColor:cream,label:Text(l.glyph,style:title(20)),onPressed:()=>open(l)),
          ]),
        ],
      ]));
  }
}
