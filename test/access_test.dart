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

  test('device approval persists until a verified grant arrives',()async{
    var approved=false;
    Future<Map<String,dynamic>> transport(String path,Map<String,Object> b)async{
      if(path=='pair'){
        expect(b['email'],'owner@example.org');
        return {'token':'secret','code':'KG-1234-5678','expires':2000000000};
      }
      expect(b['token'],'secret');
      return approved?{'state':'active','receipt':'signed-parent-${b["installation"]}'}:{'state':'waiting'};
    }
    final a=Access.testing(transport);
    await a.init();
    await a.perform('pair',email:' OWNER@example.org ');
    expect(a.waiting,isTrue);
    expect(a.premium,isFalse);
    final b=Access.testing(transport);
    await b.init();
    expect(b.pairCode,'KG-1234-5678');
    await b.refresh();
    expect(b.premium,isFalse);
    approved=true;
    await b.perform('pair-status');
    expect(b.parent,isTrue);
    expect(b.waiting,isFalse);
    final c=Access.testing((_,__)async=>throw Exception('offline'));
    await c.init();
    expect(c.parent,isTrue);
    expect(c.waiting,isFalse);
  });
  test('cancellation and expiry release the pending device without granting access',()async{
    final a=Access.testing((path,body)async=>path=='pair'?
      {'token':'test','code':'KG-AABB-CCDD','expires':2000000000}:{'state':'revoked'});
    await a.init();
    await a.perform('pair',email:'invalid');
    expect(a.message,'email');
    for(final action in ['cancel-pair','pair-status']){
      await a.perform('pair',email:'test@example.org');
      await a.perform(action);
      expect(a.premium,isFalse);
      expect(a.waiting,isFalse);
      expect(vault['pair'],isEmpty);
    }
  });
}
