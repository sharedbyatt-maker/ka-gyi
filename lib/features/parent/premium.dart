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
  }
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
        if(!a.premium)FilledButton(onPressed:a.busy?null:()=>a.price.isEmpty?a.loadPrice():a.perform('buy'),
          style:FilledButton.styleFrom(backgroundColor:amber,foregroundColor:ink),
          child:Text(a.price.isEmpty?t('ဈေးနှုန်း ကြည့်မယ်','Check price'): '${t("တစ်ကြိမ်ဝယ်မယ်","Buy once")} · ${a.price}')),
        Wrap(alignment:WrapAlignment.center,children:[
          TextButton(onPressed:a.busy?null:()=>a.perform('restore'),child:Text(t('ဝယ်ထားမှု ပြန်ယူရန်','Restore purchase'),style:title(15,paper))),
          if(a.parent) TextButton.icon(
            icon:const Icon(Icons.devices_rounded,color:amber),
            onPressed:a.busy?null:()=>showDevices(context,p),
            label:Text(t('ချိတ်ထားသောစက်များ','My devices'),style:title(15,paper))),
          TextButton(onPressed:a.busy?null:()=>a.parent?a.perform('logout'):account(context,p,false),
            child:Text(a.parent?t('အကောင့်မှထွက်ရန်','Sign out'):t('မိဘအကောင့် ဝင်ရန်','Parent sign-in'),style:title(15,paper))),
          TextButton(onPressed:a.busy?null:()=>account(context,p,true),
            child:Text(t('မိဘအကောင့်ဖျက်ရန်','Delete parent account'),style:title(14,paper))),
        ]),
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

Future<void> account(BuildContext context,Progress p,bool erase) async{
  String email='',code='';
  final a=p.access,t=p.t;
  a.message='';
  await showDialog<void>(context:context,builder:(ctx)=>ListenableBuilder(listenable:a,builder:(_,__)=>
    AlertDialog(scrollable:true,title:Text(erase?t('အကောင့်ဖျက်ရန်','Delete account'):t('မိဘအကောင့်','Parent sign-in')),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(erase?t('အီးမေးလ်နှင့် အကောင့်အသုံးပြုခွင့် အပြီးဖျက်မည်။ အရောင်းမှတ်တမ်းသာ ကျန်မည်။','Permanently remove this email, sessions and parent access. Sales records remain. Play purchases are separate.'):
          t('ရှိပြီးသား မိဘအကောင့်၏ အီးမေးလ်ကို ထည့်ပါ။','Use the email of an existing parent account.')),
        TextField(keyboardType:TextInputType.emailAddress,onChanged:(v)=>email=v.trim(),decoration:const InputDecoration(labelText:'Email')),
        TextButton(onPressed:a.busy?null:()=>a.perform('otp',email:email,erase:erase),child:Text(t('ကုဒ်ပို့ရန်','Send code'))),
        TextField(onChanged:(v)=>code=v.trim(),keyboardType:TextInputType.number,maxLength:6,decoration:InputDecoration(labelText:t('ဂဏန်း ၆ လုံး','6-digit code'))),
        if(a.busy)const LinearProgressIndicator(),
        Text(feedback(p)),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('ပိတ်မယ်','Close'))),
        FilledButton(onPressed:a.busy?null:()async{
          await a.perform(erase?'erase':'login',email:email,code:code);
          if(ctx.mounted && ['active','deleted'].contains(a.message)){Navigator.pop(ctx);}
        },child:Text(erase?t('အပြီးဖျက်မည်','Delete permanently'):t('ဝင်မယ်','Sign in')))
      ])));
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
