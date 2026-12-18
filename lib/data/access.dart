import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class Access extends ChangeNotifier {
  Access() : _transport=null;
  @visibleForTesting
  Access.testing(this._transport);
  final Future<Map<String,dynamic>> Function(String,Map<String,Object>)? _transport;
  static const channel = MethodChannel('kagyi/store');
  static const endpoint = String.fromEnvironment('KAGYI_API');
  static const publicKey = String.fromEnvironment('KAGYI_PUBLIC_KEY');
  bool _deviceTest=false;
  bool get deviceTest=>_deviceTest;
  String _previewKey='';
  String pairCode='',_pairSecret='';
  DateTime? pairExpiry;
  bool get waiting=>_pairSecret.isNotEmpty;
  bool get configured => (_deviceTest && endpoint.startsWith('https://')) || _transport != null || endpoint.startsWith('https://') && publicKey.isNotEmpty;
  bool _demo = false, _trial = false, busy = false;
  bool get demo => _demo;
  bool get premium => _trial || _grants.isNotEmpty;
  bool get parent => _grants.contains('parent');
  bool get play => _grants.contains('play');
  List<Map<String,dynamic>> devices=const [];
  bool needsLogin=false;
  final _grants = <String>{};
  String installation = '', message = '', price = '';
  final _tokens = <String,String>{};

  Future<String> _get(String id) async => await channel.invokeMethod<String>('get',{'id':id}) ?? '';
  Future<void> _save(String id,String value) async {
    await channel.invokeMethod('put',{'id':id,'value':value});
  }
  Future<bool> _valid(String source,String value) async => value.isNotEmpty &&
    await channel.invokeMethod<bool>('check',{'id':source,'value':value,
        'key':_deviceTest?_previewKey:publicKey,'installation':installation}) == true;

  Future<void> init() async {
    if(const bool.fromEnvironment('PREVIEW')){
      _demo = await channel.invokeMethod<bool>('preview') == true;
      if(_demo) return;
    }
    if(const bool.fromEnvironment('PAIRING_PREVIEW')){
      _deviceTest=await channel.invokeMethod<bool>('devicePreview')==true;
      if(_deviceTest)_previewKey=await _get('pairKey');
    }
    if(!configured)return;
    installation=await _get('installation');
    if(installation.isEmpty){
      final rng=Random.secure();
      installation=base64Url.encode(List.generate(24,(_)=>rng.nextInt(256)));
      await _save('installation',installation);
    }
    for(final id in ['play','parent']){
      try{
        final raw=await _get(id);
        if(raw.isEmpty)continue;
        final record=jsonDecode(raw);
        if(await _valid(id,record['receipt'])){
          _tokens[id]=record['token'];
          _grants.add(id);
        }
      }catch(_){await _save(id,'');}
    }
    final pending=await _get('pair');
    if(pending.isNotEmpty && !parent){
      try{_readPair(jsonDecode(pending) as Map<String,dynamic>);}
      catch(_){await _discardPair();}
    }
    if(parent && pending.isNotEmpty)await _discardPair();
  }

  void _readPair(Map<String,dynamic> record){
    pairCode=record['code'] as String;
    pairExpiry=DateTime.fromMillisecondsSinceEpoch((record['expires'] as int)*1000);
    _pairSecret=record['token'] as String;
  }
  Future<void> _discardPair()async{
    pairCode='';_pairSecret='';pairExpiry=null;
    await _save('pair','');
  }
  Future<void> _poll()async{
    if(!waiting || parent)return;
    final data=await _request('pair-status',{'token':_pairSecret});
    if(data['state']=='waiting'){message='waiting';return;}
    if(data['state']=='revoked'||data['state']=='expired'){
      await _discardPair();message='pairExpired';return;
    }
    await _accept('parent',_pairSecret,data);
    await _discardPair();
  }

  void preview(bool value) {
    if(!_demo)return;
    _trial=value;
    notifyListeners();
  }

  Future<Map<String,dynamic>> _request(String path,Map<String,Object> body) async {
    if(!configured || installation.isEmpty || _demo){throw const FormatException();}
    if(_transport!=null){return _transport(path,{...body,'installation':installation});}
    final client=HttpClient()..connectionTimeout=const Duration(seconds:10);
    try{
      final req=await client.postUrl(Uri.parse('$endpoint/api/$path'));
      req.followRedirects=false;
      req.headers.contentType=ContentType.json;
      req.write(jsonEncode({...body,'installation':installation}));
      final res=await req.close().timeout(const Duration(seconds:18));
      final data=jsonDecode(await utf8.decoder.bind(res).join().timeout(const Duration(seconds:10)));
      if(res.statusCode!=200){throw PlatformException(code:data['error']??'error');}
      return data as Map<String,dynamic>;
    }finally{client.close(force:true);}
  }

  Future<void> _clear(String id) async {
    await _save(id,'');
    if(id=='parent'){devices=const [];}
    _tokens.remove(id);
    _grants.remove(id);
  }

  Future<void> _accept(String id,String token,Map<String,dynamic> result) async {
    if(result['state']=='revoked' || result['state']=='expired'){
      if(id=='parent'){needsLogin=true;}
      await _clear(id);
      throw PlatformException(code:result['state']);
    }
    if(result['state']=='pending'){throw PlatformException(code:'pending');}
    final signed=result['receipt'] as String;
    if(!await _valid(id,signed)){throw const FormatException();}
    await _save(id,jsonEncode({'receipt':signed,'token':token}));
    _tokens[id]=token;
    _grants.add(id);
    if(id=='parent'){needsLogin=false;}
    message='active';
  }

  Future<void> _store(String action) async {
    if(action=='buy')await _save('pendingPlay','yes');
    final token=await channel.invokeMethod<String>(action).timeout(const Duration(minutes:5));
    if(token==null || token.isEmpty){
      // A store query alone cannot establish that a verified purchase was refunded.
      message='empty';
      return;
    }
    await _accept('play',token,await _request('play',{'token':token}));
    await _save('pendingPlay','');
  }

  Future<void> loadPrice() async {
    if(!configured || _demo || deviceTest || price.isNotEmpty)return;
    try{
      price=await channel.invokeMethod<String>('price')??'';
      notifyListeners();
    }catch(_){ /* Restore and retry are available even if price lookup fails. */ }
  }

  Future<void> refresh() async {
    if(!configured || _demo || busy || installation.isEmpty)return;
    busy=true;
    notifyListeners();
    try{
      if(waiting){
        try{await _poll();}catch(_){/* Retry when connectivity returns. */}
        if(parent)return;
      }
      for(final id in _tokens.keys.toList()){
        final token=_tokens[id]!;
        try{
          await _accept(id,token,await _request(id=='play'?'play':'refresh',{'token':token}));
        }catch(_){ /* A network outage must not revoke a verified receipt. */ }
      }
      try {
        if(!play && await _get('pendingPlay')=='yes'){
          await _store('restore');
        }
      }catch(_){ /* Keep the marker for the next resume. */ }
    }finally{message='';busy=false;notifyListeners();}
  }

  Future<void> perform(String action,{String email='',String code='',bool erase=false,String device=''}) async {
    if(busy)return;
    busy=true;
    message='';
    notifyListeners();
    try{
      if(!configured || _demo || installation.isEmpty){throw PlatformException(code:'setup');}
      switch(action){
        case 'pair':
          if(parent||waiting)return;
          final address=email.trim().toLowerCase();
          if(!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)){
            throw PlatformException(code:'email');
          }
          final record=await _request('pair',{'email':address});
          if(_deviceTest){
            _previewKey=record['key'] as String;
            await _save('pairKey',_previewKey);
          }else if(_transport==null && record['key']!=publicKey){
            throw PlatformException(code:'setup');
          }
          await _save('pair',jsonEncode(record));
          _readPair(record);message='waiting';
        case 'pair-status':
          await _poll();
        case 'cancel-pair':
          if(!waiting)return;
          await _request('cancel-pair',{'token':_pairSecret});
          await _discardPair();message='cancel';
        case 'request-erase':
          final current=_tokens['parent'];
          if(current==null)throw PlatformException(code:'expired');
          final result=await _request(action,{'token':current});
          if(result['ok']!=true)throw PlatformException(code:'expired');
          message='erasePending';
        case 'buy':
        case 'restore':
          if(_deviceTest)return;
          await _store(action);
        case 'otp':
          await _request('otp',{'email':email,'erase':erase});
          message='sent';
        case 'login':
          final data=await _request('login',{'email':email,'code':code});
          await _accept('parent',data['token']??'',data);
        case 'devices':
        case 'remove':
          final session=_tokens['parent'];
          if(session==null){throw PlatformException(code:'expired');}
          devices=const [];
          final result=await _request(action,{'token':session,if(action=='remove')'device':device});
          if(result['state']=='expired' || result['state']=='revoked'){
            needsLogin=true;
            await _clear('parent');
            throw PlatformException(code:result['state']);
          }
          devices=List<Map<String,dynamic>>.from(result['devices']);
          if(action=='remove'){message='removed';}
        case 'logout':
          final token=_tokens['parent'];
          await _clear('parent');
          if(token!=null){
            try{await _request('logout',{'token':token});}catch(_){}
          }
          needsLogin=false;
          message='signedOut';
        case 'erase':
          await _request('erase',{'email':email,'code':code});
          await _clear('parent');
          needsLogin=false;
          message='deleted';
      }
    } on PlatformException catch(e){
      message=e.code;
      if(action=='buy' && e.code=='cancel'){await _save('pendingPlay','');}
    }
    catch(_){message='network';}
    finally{busy=false;notifyListeners();}
  }
}
