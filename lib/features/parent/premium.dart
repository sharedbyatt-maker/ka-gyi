import 'dart:async';
import 'package:flutter/services.dart' show Clipboard,ClipboardData;
import 'package:flutter/material.dart';
import '../../data/progress.dart';
import '../../data/access.dart';
import '../../core/paper.dart';

String feedback(Progress p) {
  final t=p.t;
  return switch(p.access.message){
    'active'=>t('အသုံးပြုခွင့်ရပါပြီ','Premium active'),
    'deviceLimit'=>t('စက် ၃ လုံး ပြည့်နေပါပြီ။ ဝင်ထားသည့်စက်မှ စက်ဟောင်းတစ်လုံး ဖြုတ်ပြီး ကုဒ်အသစ်တောင်းပါ။','3 devices in use. Remove one from a signed-in device, then request a new code.'),
    'removed'=>t('စက်ဖြုတ်ပြီးပါပြီ','Device removed'),
    'deleted'=>t('အကောင့်ဖျက်ပြီးပါပြီ','Account deleted'),
    'signedOut'=>t('ထွက်ပြီးပါပြီ','Signed out'),
    'waiting'=>t('အတည်ပြုချက် စောင့်နေပါသည်','Waiting for approval'),
    'email'=>t('အီးမေးလ် အမှန်ထည့်ပါ','Enter a valid email'),
    'pairExpired'=>t('စက်ကုဒ် သက်တမ်းကုန်ပြီ သို့မဟုတ် ပယ်ဖျက်ထားသည်','Device code expired or cancelled'),
    'erasePending'=>t('ဖျက်ရန် တောင်းဆိုပြီးပါပြီ။ မူလဆက်သွယ်ခဲ့သည့်နေရာမှ ပိုင်ရှင်ဖြစ်ကြောင်း အတည်ပြုပါ။','Deletion requested. Verify ownership through your original contact.'),
    'sent'=>t('အကောင့်ရှိပါက အီးမေးလ်ထဲမှ ကုဒ်ကို ၁၀ မိနစ်အတွင်း ထည့်ပါ။','If registered, enter the code in your email within 10 minutes.'),
    'pending'=>t('ငွေပေးချေမှု စောင့်ဆိုင်းဆဲ','Payment pending. Restore once approved.'),
    'code'=>t('ကုဒ်မှားနေသည် သို့မဟုတ် သက်တမ်းကုန်ပြီ','Invalid or expired code'),
    'slow'=>t('ခဏကြာမှ ထပ်ကြိုးစားပါ','Too many attempts. Try later.'),
    'empty'||'revoked'||'expired'=>t('ဝယ်ယူမှု မတွေ့ပါ။ ပြန်ဝင်ကြည့်ပါ။','No active purchase. Check your account.'),
    'setup'=>t('ဝန်ဆောင်မှု မချိတ်ဆက်ရသေးပါ','Service not configured'),
    'cancel'||''=>'',
    _=>t('ချိတ်ဆက်၍ မရသေးပါ။ ထပ်ကြိုးစားပါ။','Unable to connect. Please retry.'),
  };
}

class PremiumPanel extends StatefulWidget {
  final Progress p;
  const PremiumPanel(this.p,{super.key});
  @override
  State<PremiumPanel> createState()=>_PremiumPanelState();
}
class _PremiumPanelState extends State<PremiumPanel>{
  @override
  void initState(){
    super.initState();
    if(!widget.p.access.premium)widget.p.access.loadPrice();
    poll=Timer.periodic(const Duration(seconds:30),(_){
      final a=widget.p.access;
      if(a.waiting && WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed){
        unawaited(a.perform('pair-status'));
      }
    });
  }
  late final Timer poll;
  @override
  void dispose(){poll.cancel();super.dispose();}
  @override
  Widget build(BuildContext context){
    final p=widget.p,a=p.access,t=p.t;
    return Container(decoration:card(ink),padding:const EdgeInsets.all(16),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        const Icon(Icons.workspace_premium_rounded,size:32,color:amber),
        const SizedBox(width:8),
        Expanded(child:Text('Ka Gyi Premium',style:title(21,paper))),
        if(a.premium)const Icon(Icons.verified_rounded,color:amber)
      ]),
      const SizedBox(height:8),
      Text(a.premium?t('အသုံးပြုနိုင်ပါပြီ • ဗျည်း ၃၃ လုံး','Active · All 33 letters'):
        t('အခမဲ့ ၁၀ လုံး • တစ်ကြိမ်ဝယ်ရုံနဲ့ ၃၃ လုံးလုံး အမြဲလေ့ကျင့်နိုင်မယ်','10 free letters · One purchase unlocks all 33 for life'),style:title(16,paper)),
      Text(t('ကလေး ၅ ယောက် • အသေးစိတ်မှတ်တမ်း • ဂုဏ်ပြုလက်မှတ်','5 learners · Detailed reports · Certificates'),style:const TextStyle(color:paper)),
      const SizedBox(height:10),
      if(a.demo)...[
        Text(t('စမ်းသပ်ဗားရှင်း • ငွေမဖြတ်ပါ','Test version · No charges'),style:title(15,amber)),
        FilledButton(onPressed:()=>a.preview(!a.premium),
          style:FilledButton.styleFrom(backgroundColor:amber,foregroundColor:ink),
          child:Text(a.premium?t('အခမဲ့သို့ ပြန်သွားမယ်','Return to free'):t('Premium စမ်းသုံးမယ်','Try Premium'))),
      ]else if(!a.configured)Text(t('ဝန်ဆောင်မှု မချိတ်ဆက်ရသေးပါ','Service not configured'),style:title(15,amber))
      else ...[
        if(a.busy)const LinearProgressIndicator(color:amber),
        if(a.deviceTest)Text(t('စက်ချိတ်ဆက်မှု စမ်းသပ်ဗားရှင်း • ငွေမဖြတ်ပါ','Device test · No billing'),style:title(15,amber)),
        if(!a.premium && !a.deviceTest)FilledButton(onPressed:a.busy?null:()=>a.price.isEmpty?a.loadPrice():a.perform('buy'),
          style:FilledButton.styleFrom(backgroundColor:amber,foregroundColor:ink),
          child:Text(a.price.isEmpty?t('ဈေးနှုန်း ကြည့်မယ်','Check price'): '${t("တစ်ကြိမ်ဝယ်မယ်","Buy once")} · ${a.price}')),
        Wrap(alignment:WrapAlignment.center,children:[
          if(!a.deviceTest)TextButton(onPressed:a.busy?null:()=>a.perform('restore'),child:Text(t('ဝယ်ထားမှု ပြန်ယူရန်','Restore purchase'),style:title(15,paper))),
          if(a.parent) TextButton.icon(
            icon:const Icon(Icons.devices_rounded,color:amber),
            onPressed:a.busy?null:()=>showDevices(context,p),
            label:Text(t('ချိတ်ထားသောစက်များ','My devices'),style:title(15,paper))),
          if(a.parent)...[
            TextButton(onPressed:a.busy?null:()=>a.perform('logout'),child:Text(t('အကောင့်မှထွက်ရန်','Sign out'),style:title(15,paper))),
            TextButton(onPressed:a.busy?null:()=>requestDeletion(context,p),child:Text(t('မိဘအကောင့်ဖျက်ရန်','Delete parent account'),style:title(14,paper))),
          ],
        ]),
        if(!a.parent && !a.waiting)
          OutlinedButton.icon(onPressed:a.busy?null:()=>account(context,p),icon:const Icon(Icons.phonelink_lock,color:amber),
            label:Text(t('မိဘအကောင့်နှင့် စက်ချိတ်ရန်','Link a parent device'),style:title(15,paper))),
        if(a.waiting)...[
          Text(t('စက်ကုဒ် • အတည်ပြုချက်ရပြီးမှသာ အသုံးပြုနိုင်ပါမည်။','Device code · Approval required.'),style:title(14,paper)),
          SelectableText(a.pairCode,style:title(24,amber),textAlign:TextAlign.center),
          Text('${t("သက်တမ်းကုန်ချိန်","Expires")} ${a.pairExpiry.toString().substring(0,16)}',style:const TextStyle(color:paper)),
          Wrap(alignment:WrapAlignment.center,children:[
            TextButton(onPressed:()async{
              await Clipboard.setData(ClipboardData(text:a.pairCode));
              if(context.mounted) {ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('ကုဒ်ကူးပြီးပါပြီ','Code copied'))));}
            },child:Text(t('ကုဒ်ကူးရန်','Copy code'),style:title(14,paper))),
            TextButton(onPressed:a.busy?null:()=>a.perform('pair-status'),child:Text(t('ပြန်စစ်ရန်','Check status'),style:title(14,paper))),
            TextButton(onPressed:a.busy?null:()=>a.perform('cancel-pair'),child:Text(t('ကုဒ်ပယ်ဖျက်ရန်','Cancel request'),style:title(14,paper))),
          ]),
        ],
        if(a.needsLogin && !a.parent) Text(t('မိဘအကောင့် ပြန်ဝင်ပြီး ဝယ်ထားမှုကို ပြန်စစ်ပါ။ မှတ်တမ်းများ မပျက်ပါ။','Sign back in to check access. Local progress is safe.'),style:title(15,amber)),
        if(feedback(p).isNotEmpty)Text(feedback(p),style:title(15,amber)),
      ]
    ]));
  }
}
Future<void> showDevices(BuildContext context,Progress p) async{
  final a=p.access,t=p.t;
  await a.perform('devices');
  if(!context.mounted || !a.parent){return;}
  await showDialog<void>(context:context,builder:(ctx)=>ListenableBuilder(
    listenable:a,builder:(_,__)=>AlertDialog(
      scrollable:true,
      title:Text(t('ချိတ်ထားသောစက်များ','My devices')),
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(t('စက် ၃ လုံးအထိ ချိတ်နိုင်သည်။ ဖြုတ်ထားသောစက် အင်တာနက်ပြန်ရချိန်တွင် ပြောင်းလဲပါမည်။','Up to 3 devices. Removed devices lose parent access when they reconnect.')),
        if(a.busy)const LinearProgressIndicator(),
        for(final item in a.devices)
          ListTile(contentPadding:EdgeInsets.zero,
            title:Text(item['current']==1?t('ဒီစက်','This device'):t('အခြားစက်','Other device')),
            subtitle:Text('${item["label"]} · ${DateTime.fromMillisecondsSinceEpoch((item["lastSeen"] as int)*1000).toString().substring(0,10)}'),
            trailing:item['current']==1?const Icon(Icons.verified_rounded,color:teal):IconButton(
              tooltip:t('စက်ဖြုတ်မယ်','Remove device'),
              icon:const Icon(Icons.link_off_rounded),
              onPressed:a.busy?null:()async{
                final ok=await showDialog<bool>(context:ctx,builder:(d)=>AlertDialog(
                  title:Text('${t("စက်ဖြုတ်မလား","Remove device")} · ${item["label"]}?'),
                  actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:Text(t('ပယ်ဖျက်','Cancel'))),
                    FilledButton(onPressed:()=>Navigator.pop(d,true),child:Text(t('ဖြုတ်မယ်','Remove')))]));
                if(ok==true && ctx.mounted){await a.perform('remove',device:item['id']);}
              })),
        if(feedback(p).isNotEmpty)Text(feedback(p))
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('ပိတ်မယ်','Close')))]
    )));
}

Future<void> account(BuildContext context,Progress p) async{
  String email='';
  final a=p.access,t=p.t;
  a.message='';
  await showDialog<void>(context:context,builder:(ctx)=>ListenableBuilder(listenable:a,builder:(_,__)=>
    AlertDialog(scrollable:true,title:Text(t('မိဘအကောင့်နှင့် ချိတ်ရန်','Link a parent device')),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(t('မိဘ၏ အီးမေးလ်ကိုသာ ထည့်ပါ။ စက်ကုဒ်သည် ၂၄ နာရီအထိ အသုံးပြုနိုင်ပါသည်။ မိသားစုတစ်စု စက် ၃ လုံးအထိ ချိတ်နိုင်ပါသည်။','Use only the parent email. Device codes last 24 hours. Up to three devices per family.')),
        TextField(keyboardType:TextInputType.emailAddress,onChanged:(v)=>email=v.trim(),decoration:const InputDecoration(labelText:'Email')),
        if(a.busy)const LinearProgressIndicator(),
        Text(feedback(p)),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('ပိတ်မယ်','Close'))),
        FilledButton(onPressed:a.busy?null:()async{
          await a.perform('pair',email:email);
          if(ctx.mounted && a.waiting){Navigator.pop(ctx);}
        },child:Text(t('စက်ကုဒ်ယူရန်','Get device code')))
      ])));
}

Future<void> requestDeletion(BuildContext context,Progress p)async{
 final t=p.t;
 final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
  scrollable:true,title:Text(t('အကောင့်ဖျက်ရန် တောင်းဆိုမလား','Request account deletion?')),
  content:Text(t('ပိုင်ရှင်အတည်ပြုပြီးလျှင် အီးမေးလ်နှင့် မိသားစုစက်အားလုံး၏ အသုံးပြုခွင့်ကို အပြီးဖျက်မည်။ အရောင်းမှတ်တမ်းနှင့် Play ဝယ်ယူမှု ကျန်ပါမည်။','After owner verification, remove the email and parent access on all devices. Accounting records and Play purchases remain.')),
  actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('မလုပ်တော့ပါ','Cancel'))),
  FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('တောင်းဆိုမယ်','Request deletion')))]));
 if(ok==true && context.mounted) {await p.access.perform('request-erase');}
}

class FamilyPanel extends StatelessWidget{
  final Progress p;
  const FamilyPanel(this.p,{super.key});
  Future<void> choose(BuildContext context,int i)async{
    var name=p.name(i);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,
      title:Text(p.t('ကလေးရွေးရန်','Choose learner')),
      content:TextFormField(initialValue:name,maxLength:20,onChanged:(v)=>name=v,
        decoration:InputDecoration(labelText:p.t('အမည်ပြောင် • ဒီစက်မှာသာ','Nickname · only on this device'))),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(p.t('မလုပ်တော့ပါ','Cancel'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(p.t('ရွေးမယ်','Select'))),
      ]));
    if(ok==true && context.mounted){
      Navigator.pop(context);
      p.switchProfile(i,name);
    }
  }
  @override
  Widget build(BuildContext context){
    final t=p.t;
    return Column(children:[
      if(p.unlockedAll)...[
        ExpansionTile(leading:const Icon(Icons.people_alt_rounded),title:Text(t('မိသားစု','Family')),subtitle:Text(p.name(p.profile)),
          children:[for(int i=0;i<5;i++)ListTile(title:Text(p.name(i)),onTap:()=>choose(context,i),
            leading:CircleAvatar(child:Text('${i+1}')),trailing:i==p.profile?const Icon(Icons.check_circle,color:teal):null)]),
        ListTile(leading:const Icon(Icons.workspace_premium_rounded,color:orange),
          title:Text(t('ဂုဏ်ပြုလက်မှတ်','Learning certificate')),
          subtitle:Text('${p.name(p.profile)} · ${p.completed.length}/33'),
          enabled:p.completed.length==33,
          onTap:()async{
            if(!p.unlockedAll || p.completed.length!=33)return;
            try{
              await Access.channel.invokeMethod('certificate',{'name':p.name(p.profile),'date':DateTime.now().toIso8601String().substring(0,10)});
            }catch(_){
              if(context.mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('သိမ်း၍မရပါ','Could not save PDF'))));}
            }
          }),
      ],
      TextButton(onPressed:()async{
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:Text(t('ကလေးအားလုံး၏ မှတ်တမ်းကို ဖျက်မလား','Clear all local learner records?')),
          content:Text(t('ကြယ်၊ စတစ်ကာနှင့် လေ့ကျင့်မှုများကို ပြန်ယူ၍မရပါ။','All stars, stickers and progress will be lost. This cannot be undone.')),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('ပယ်ဖျက်','Cancel'))),
            TextButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('အပြီးဖျက်မည်','Delete permanently')))]));
        if(ok==true && context.mounted){Navigator.pop(context);p.clearLocal();}
      }, child:Text(t('သင်ယူမှုမှတ်တမ်းများ ဖျက်ရန်','Clear local progress')))
    ]);
  }
}
