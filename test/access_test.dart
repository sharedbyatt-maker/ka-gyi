import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ka_gyi/data/access.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final vault=<String,String>{};
  setUp((){
    vault.clear();
    messenger.setMockMethodCallHandler(Access.channel,(call)async{
      final id=call.argument<String>('id')??'';
      switch(call.method){
        case 'get': return vault[id]??'';
        case 'put':vault[id]=call.argument<String>('value')!;return true;
        case 'check':return call.argument<String>('value')=='signed-$id-${call.argument<String>("installation")}';
        case 'restore':
        case 'buy':return 'play-token';
      }
      throw PlatformException(code:'missing');
    });
  });
  tearDown(()=>messenger.setMockMethodCallHandler(Access.channel,null));
  test('offline grant verifies at startup, survives outage and rejects device change and revocation',()async{
    var state='active';
    final a=Access.testing((route,b)async=>{'state':state,'receipt':'signed-parent-${b["installation"]}','token':'opaque'});
    await a.init();
    await a.perform('login',email:'p@example.com',code:'000000');
    expect(a.parent,isTrue);
    final b=Access.testing((_,__)async=>throw Exception('offline'));
    await b.init();
    await b.refresh();
    expect(b.parent,isTrue);
    final original=vault['installation']!;
    vault['installation']='new';
    final c=Access.testing((_,__)async=>{});
    await c.init();
    expect(c.premium,isFalse);
    vault['installation']=original;
    state='revoked';
    await a.refresh();
    expect(a.premium,isFalse);
    expect(vault['parent'],isEmpty);
  });
  test('pending purchase retries on resume and independent grant survives sign out',()async{
    var pending=true;
    final a=Access.testing((path,body)async{
      if(path=='play' && pending)return {'state':'pending'};
      final source=path=='play'?'play':'parent';
      return {'state':'active','token':'opaque','receipt':'signed-$source-${body["installation"]}'};
    });
    await a.init();
    await a.perform('buy');
    expect(a.premium,isFalse);
    pending=false;
    await a.refresh();
    expect(a.play,isTrue);
    await a.perform('login');
    expect(a.parent,isTrue);
    await a.perform('logout');
    expect(a.parent,isFalse);
    expect(a.premium,isTrue);
    expect(vault['pendingPlay'],isEmpty);
  });
}
