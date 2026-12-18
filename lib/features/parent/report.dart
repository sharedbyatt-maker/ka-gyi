import 'package:flutter/material.dart';
import '../../core/paper.dart';
import '../../data/progress.dart';

class Report extends StatelessWidget {
  final Progress p;
  const Report(this.p,{super.key});

  String accuracy(int hits,int count) => count == 0 ? '—' : '$hits/$count (${(hits*100/count).round()}%)';

  @override
  Widget build(BuildContext context) {
    final data = p.learning;
    final today = data.today;
    final t = p.t;
    final strong = p.letters.where((l)=>data.stats(l.id).confident).length;
    final focus = p.recommendations.where((l)=>data.stats(l.id).needsHelp).map((l)=>l.glyph).join('၊ ');
    String date(int d) {
      final day = DateTime.fromMillisecondsSinceEpoch(d*Duration.millisecondsPerDay,isUtc:true);
      return '${day.day}/${day.month}';
    }
    Widget row(String day,String writes,String quiz,{bool bold=false}) {
      final style = title(bold ? 16 : 15, bold ? ink : const Color(0xff315b55));
      return Padding(padding:const EdgeInsets.symmetric(vertical:5),
        child:Row(children:[
          Expanded(flex:3,child:Text(day,style:style)),
          Expanded(flex:3,child:Text(writes,style:style,textAlign:TextAlign.center)),
          Expanded(flex:5,child:Text(quiz,style:style,textAlign:TextAlign.end)),
        ]));
    }
    Widget detail(Letter l) {
      final s = data.stats(l.id);
      final status = s.needsHelp ? t('ထပ်လေ့ကျင့်ရန်','Practise more') :
        s.confident ? t('ကျွမ်းကျင်','Confident') :
        s.questions+s.writings>0 || p.stars(l)>0 ? t('သင်ယူဆဲ','Learning') : t('မစရသေး','New');
      final due = s.dueOn(today) ? t('ဒီနေ့','Today') : date(s.due);
      return ListTile(contentPadding:EdgeInsets.zero,
        title:Text('${l.glyph}  ·  $status  ·  ★ ${p.stars(l)}',style:title(16)),
        subtitle:Text([
          '${t("ရေးပြီး","Writes")} ${s.writings}   •   ${t("ပထမအဖြေမှန်","First try")} ${accuracy(s.correct,s.questions)}',
          if(s.writings>0) '${t("ပြန်နွှေးရန်","Review")}  $due',
        ].join('\n')));
    }
    return ExpansionTile(
      leading:const Icon(Icons.insights_rounded,color:teal),
      title:Text(t('သင်ယူမှုမှတ်တမ်း','Learning report'),style:title(18)),
      subtitle:Text('${t("ကျွမ်းကျင်","Confident")}  $strong/33'),
      childrenPadding:const EdgeInsets.all(10),
      expandedCrossAxisAlignment:CrossAxisAlignment.start,
      children:[
        Text('${t("နောက်ထပ်ရေးရန်","Next up")}  ·  ${p.recommended.name}',style:title(18)),
        if(focus.isNotEmpty) Text('${t("ထပ်လေ့ကျင့်ရန်","Practise more")}  $focus'),
        Text(t('ကျွမ်းကျင်အဆင့်ရဖို့ မတူတဲ့ ၃ ရက်မှာ ကြယ် ၃ ပွင့်စီရပြီး ဉာဏ်စမ်းကို ပထမအကြိမ်မှာ အနည်းဆုံး ၂ ကြိမ် မှန်ဖို့နဲ့ လတ်တလော အခက်အခဲ ကင်းဖို့ လိုပါတယ်။','Confidence requires three separate three-star days, two recent first-try successes and no current difficulty.')),
        const Divider(),
        Text(t('နောက်ဆုံး ၇ ရက်','Last 7 days'),style:title()),
        Text(t('နေ့စဉ် ဗျည်း ၂ လုံးနဲ့ ဉာဏ်စမ်း ၃ ခု ပြီးရင် ✓ ပြပါမယ်။','✓ marks two different letters and three finished quizzes.')),
        row(t('ရက်','Day'),t('ရေးကြိမ်','Writes'),t('ပထမအဖြေမှန်','First try'),bold:true),
        for(int d=today;d>today-7;d--)
          row('${date(d)}${data.day(d).done?" ✓":""}','${data.day(d).writings}',accuracy(data.day(d).correct,data.day(d).attempts)),
        const Divider(),
        if(p.unlockedAll) ...[
        Text(t('ဗျည်းတစ်လုံးချင်း','By letter'),style:title()),
        Text(t('v1.3 ကစပြီး လေ့ကျင့်မှုတွေကို ဒီစက်မှာပဲ မှတ်ထားပါတယ်။','Activity since v1.3 on this device.')),
        for(final l in p.letters) detail(l),
        ],
      ]);
  }
}
