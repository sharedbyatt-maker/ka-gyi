import 'fake_access.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/learning.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/parent/report.dart';
import 'package:ka_gyi/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(()=>SharedPreferences.setMockInitialValues({'soundEnabled':false,'locale':'en'}));

  test('mission counts distinct letters, retries and local midnight',() async {
    final prefs = await SharedPreferences.getInstance();
    var now = DateTime(2026,12,31,23,59);
    final a = Learning(prefs,now:()=>now);
    a.write(1,3);
    a.write(1,3);
    a.answer(2,right:false,first:true);
    a.answer(2,right:false,first:false);
    a.answer(2,right:true,first:false);
    a.answer(3,right:true,first:true);
    a.answer(4,right:true,first:true);
    expect(a.daily.done,isFalse);
    a.write(2,2);
    final b = Learning(prefs,now:()=>now);
    expect(b.daily.done,isTrue);
    expect(b.daily.attempts,3);
    expect(b.daily.correct,2);
    expect(b.stats(2).questions,1);
    expect(b.stats(1).stage,1);
    now=DateTime(2027);
    expect(b.daily.done,isFalse);
    expect(b.day(b.today-1).done,isTrue);
    now=DateTime(2027,2);
    b.write(1,1);
    expect(b.day(b.today-32).writings,0);
    expect(b.stats(1).writings,3);
  });

  test('review intervals, confidence, assistance and recovery',() async {
    var now = DateTime(2026,4);
    final a=Learning(await SharedPreferences.getInstance(),now:()=>now);
    for(final gap in [1,3,7,14]){
      a.write(1,3);
      expect(a.stats(1).due,a.today+gap);
      expect(a.stats(1).dueOn(a.today+gap-1),isFalse);
      now=now.add(Duration(days:gap));
      expect(a.priority(1,3),4);
    }
    expect(a.stats(1).confident,isFalse);
    for(var i=0;i<2;i++){a.answer(1,right:true,first:true);}
    expect(a.stats(1).assistance,-1);
    a.write(1,1);
    expect(a.stats(1).assistance,3);
    expect(a.stats(1).stage,0);
    a.write(1,3);
    expect(a.stats(1).assistance,0);
  });

  test('legacy stars survive damaged analytics; gates and priority hold',() async {
    SharedPreferences.setMockInitialValues({'completed':'{"1":3}',Learning.key:'{'});
    final p=await Progress.load();
    final a=p.letters.first, b=p.letters[2], locked=p.letters.last;
    expect(p.recommended.id,2);
    expect(p.prefs.get('learning.recovery'),'{');
    p.recordAnswer(locked,right:true,first:true);
    p.complete(locked,3);
    expect(p.learning.daily.attempts,0);
    expect(p.learning.daily.writings,0);
    p.recordAnswer(b,right:false,first:true);
    expect(p.recommended,b);
    expect(p.learning.quizWeight(b.id),greaterThan(p.learning.quizWeight(a.id)));
    p.recordAnswer(b,right:true,first:false);
    expect(p.quizScore,1);
    expect(p.learning.stats(b.id).correct,0);
    p.complete(a,1);
    expect(p.stars(a),3);
    final random=Random(42);
    for(var i=0;i<100;i++){
      final target=p.quizTarget(previous:b,random:random);
      expect(target,isNot(b));
      expect(p.locked(target),isFalse);
    }
  });

  testWidgets('mission opens a quiz and report expands on a narrow phone',(tester) async {
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(320,640);
    addTearDown(tester.view.reset);
    final p=(await tester.runAsync(()=>Progress.load(service:FakeAccess())))!;
    p.complete(p.letters.first,3);
    p.complete(p.letters[1],3);
    await tester.pumpWidget(KaGyiApp(p));
    await tester.tap(find.textContaining('Quiz  ·'));
    await tester.pump();
    expect(find.textContaining('Which letter?'),findsOneWidget);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Report(p)))));
    await tester.tap(find.text('Learning report'));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'),findsOneWidget);
    expect(find.text('By letter'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
