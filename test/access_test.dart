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
      final args=(call.arguments as Map?)??{};
      final id=args['id']??'';
      switch(call.method){
        case 'get': return vault[id]??'';
        case 'put':vault[id]=args['value']!;return true;
        case 'check':return args['value']=='signed-$id-${args["installation"]}';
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
  test('offline recovery, 3-device error and parent session renewal',()async{
    String state='active';
    final a=Access.testing((route,b)async{
      if(state=='offline'){throw Exception('network');}
      if(state=='deviceLimit'){throw PlatformException(code:'deviceLimit');}
      if(route=='devices' || route=='remove'){
        return {'state':'active','devices':<Map<String,dynamic>>[
          {'id':'one','current':1},
          if(b['device']!='two'){'id':'two','current':0},
        ]};
      }
      return {'state':state,'receipt':'signed-parent-${b["installation"]}','token':'session'};
    });
    await a.init();
    state='deviceLimit';
    await a.perform('login');
    expect(a.message,'deviceLimit');
    expect(a.premium,isFalse);
    state='active';
    await a.perform('login');
    await a.perform('devices');
    expect(a.devices,hasLength(2));
    await a.perform('remove',device:'two');
    expect(a.devices.single['current'],1);
    state='offline';
    await a.refresh();
    expect(a.parent,isTrue);
    state='expired';
    await a.refresh();
    expect(a.needsLogin,isTrue);
    expect(a.parent,isFalse);
    expect(a.devices,isEmpty);
    state='active';
    await a.perform('login');
    expect(a.needsLogin,isFalse);
    expect(a.premium,isTrue);
  });
}
