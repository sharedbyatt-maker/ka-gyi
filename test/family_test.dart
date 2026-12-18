import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/access.dart';
import 'package:ka_gyi/data/progress.dart';
import 'package:ka_gyi/features/parent/premium.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fake_access.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(()=>SharedPreferences.setMockInitialValues({'unlockedAll':true,'completed':'{"1":3}','locale':'en','soundEnabled':false}));
  test('v1.3 stars survive but legacy switch and preview call do not grant access',()async{
    final p=await Progress.load();
    p.access.preview(true);
    expect(p.unlockedAll,isFalse);
    expect(p.stars(p.letters.first),3);
    p.switchProfile(1,'blocked');
    expect(p.profile,0);
    p.complete(p.letters.last,3);
    expect(p.stars(p.letters.last),0);
  });
  test('five separate histories survive reload and erase locally',()async{
    final p=await Progress.load(service:FakeAccess());
    p.switchProfile(4,'B');
    expect(p.completed,isEmpty);
    p.complete(p.letters.last,2);
    p.recordAnswer(p.letters.last,right:true,first:true);
    final copy=await Progress.load(service:FakeAccess());
    expect(copy.profile,4);
    expect(copy.name(4),'B');
    expect(copy.learning.daily.rounds,1);
    expect(copy.stars(copy.letters.last),2);
    copy.switchProfile(0,'A');
    expect(copy.quizScore,0);
    expect(copy.learning.daily.rounds,0);
    expect(copy.stars(copy.letters.first),3);
    copy.clearLocal();
    expect(copy.completed,isEmpty);
    copy.switchProfile(4,'');
    expect(copy.quizScore,0);
    expect(copy.learning.daily.rounds,0);
  });
  test('unconfigured billing fails closed',()async{
    final a=Access();
    await a.perform('buy');
    expect(a.premium,isFalse);
    expect(a.message,'setup');
  });
  testWidgets('parent cards fit a narrow screen and certificate requires all letters',(tester)async{
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(320,640);
    addTearDown(tester.view.reset);
    final p=(await tester.runAsync(()=>Progress.load(service:FakeAccess())))!;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Column(children:[PremiumPanel(p),FamilyPanel(p)])))));
    expect(find.text('Ka Gyi Premium'),findsOneWidget);
    expect(tester.widget<ListTile>(find.widgetWithText(ListTile,'Learning certificate')).enabled,isFalse);
    await tester.tap(find.text('Family'));
    await tester.pumpAndSettle();
    expect(find.text('Learner 5'),findsOneWidget);
  });
}
