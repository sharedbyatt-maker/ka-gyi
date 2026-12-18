import {test} from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import {generateKeyPairSync,verify} from 'node:crypto';
import worker,{totp} from './worker.ts';
const db=new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('./migrations/0001.sql',import.meta.url),'utf8'));
db.exec(readFileSync(new URL('./migrations/0002_security.sql',import.meta.url),'utf8'));
let clock=1800000029,session='',ackFails=false;
db.exec(readFileSync(new URL("./migrations/0003_expiry.sql",import.meta.url),"utf8"));
db.exec(readFileSync(new URL("./migrations/0004_pairing.sql",import.meta.url),"utf8"));
db.function("unixepoch",()=>clock);
Date.now=()=>clock*1000;
function prepare(query){
 const s=db.prepare(query);
 let args=[];
 return {bind(...values){args=values;return this},first:()=>s.get(...args),run:()=>({meta:s.run(...args)}),all:()=>({results:s.all(...args)})};
}
const {privateKey,publicKey}=generateKeyPairSync("rsa",{modulusLength:2048});
const pem=privateKey.export({format:"pem",type:"pkcs8"});
const env={LEGACY_EMAIL_LOGIN:"true",SALES_ENABLED:"true",RESEND_KEY:"mock",MAIL_FROM:"test@example.org",DB:{prepare,batch:statements=>statements.map(s=>s.run())},SIGNING_KEY:pem,ADMIN_KEY:'a'.repeat(35),ADMIN_TOTP:'B'.repeat(32),OTP_SECRET:'c'.repeat(40),PLAY_CREDENTIALS:JSON.stringify({private_key:pem,client_email:"test@example.org"})};
const email="test@example.org",installation='d'.repeat(32);
let code,state=0,ack=0;
globalThis.fetch=async(url,opts)=>{
 if(url.includes("resend.com")){code=JSON.parse(opts.body).text.match(/\d{6}/)[0];return Response.json({})}
 if(url.includes('oauth2.'))return Response.json({access_token:'test'});
 if(url.endsWith(':acknowledge')){ack++;return Response.json({},{status:ackFails?503:200})}
 if(!url.includes('androidpublisher'))throw Error();
 return Response.json({purchaseState:state,orderId:'123',acknowledgementState:0,consumptionState:0});
};
async function call(path,body={},status=200,auth=true){
 const req=new Request("https://local/api/"+path,{method:"POST",headers:{"content-type":"application/json",Authorization:"Bearer "+(path==="admin/login"?env.ADMIN_KEY:auth?session:""),"X-Code":body.otp||""},body:JSON.stringify({email,installation,...body})});
 const r=await worker.fetch(req,env); const v=await r.json();
 assert.equal(r.status,status,path+" "+JSON.stringify(v));return v;
}
async function login(offset=0,status=200){
 const v=await call("admin/login",{otp:await totp(env.ADMIN_TOTP,clock+offset)},status);
 if(v.token)session=v.token;
}
test("single-use TOTP, clock drift, logout and 15 minute absolute expiry",async()=>{
 await login(-60,403);
 await login(60,403);
 await login(30);
 await login(30,403);
 await call("admin/logout");
 await call("admin/list",{},403);
 await login(30,403);
 clock+=300;
 await login(-30);
 clock+=899;
 await call("admin/list");
 clock++;
 await call("admin/list",{},403);
});
test('Admin MFA, duplicate sales, OTP replay, device binding, revoke, delete',async()=>{
 await login();
 const data={provider:"WavePay",amount:9900,reference:"abcde",confirmed:true};
 await call("admin/sale",data,403,false);
 delete env.SALES_ENABLED;
 await call("admin/sale",data,503);
 env.SALES_ENABLED="true";
 const mail=env.RESEND_KEY;
 delete env.RESEND_KEY;
 await call("admin/sale",data,503);
 env.RESEND_KEY=mail;
 await call("admin/sale",{...data,confirmed:false},400);
 const sale=await call("admin/sale",data);
 clock+=1;
 await call("admin/sale",data,409);
 assert.equal((await call("admin/list")).totals.total,9900);
 await call("otp");
 await call("erase",{code},403);
 const parentLogin=await call("login",{code});
 await call("login",{code},403);
 const [body,sig]=parentLogin.receipt.split(".");
 assert.ok(verify("SHA256",Buffer.from(body),publicKey,Buffer.from(sig,"base64url")));
 assert.equal(JSON.parse(Buffer.from(body,'base64url')).installation,installation);
 const token=parentLogin.token;
 assert.equal((await call("refresh",{token})).state,"active");
 assert.equal((await call("refresh",{token,installation:"x".repeat(32)})).state,"revoked");
 await call("admin/revoke",{id:sale.id});
 assert.equal((await call("refresh",{token})).state,"revoked");
 await call("otp",{erase:true});
 await call("erase",{code});
 assert.equal(db.prepare("select email from sales").get().email,null);
 assert.equal(db.prepare("select count(*) n from sessions").get().n,0);
});
test("Pending, verified, refunded Play order",async()=>{
 const order={token:"abcde".repeat(20)};
 state=2;assert.equal((await call('play',order)).state,'pending');assert.equal(ack,0);
 state=0;assert.ok((await call('play',order)).receipt);assert.equal(ack,1);
 state=1;assert.equal((await call('play',order)).state,'revoked');
 assert.equal(db.prepare("select count(*) n from purchases").get().n,1);
});
test("ack failure never activates and pending does not require receipt signing",async()=>{
 const order={token:"x".repeat(40)};
 const key=env.SIGNING_KEY;
 try{
   env.SIGNING_KEY="not a key";state=2;
   assert.deepEqual(await call("play",order),{state:"pending"});
   state=1;
   assert.deepEqual(await call("play",order),{state:"revoked"});
 }finally{env.SIGNING_KEY=key}
 state=0;ackFails=true;
 await call("play",order,503);
 assert.equal(db.prepare("select count(*) n from purchases where active=1").get().n,0);
 ackFails=false;
 assert.ok((await call("play",order)).receipt);
 assert.equal(db.prepare("select count(*) n from purchases where active=1").get().n,1);
});
test("atomic quota, same-install rotation, removal, recovery and admin reset",async()=>{
 clock+=1800;await login();
 const sale=await call("admin/sale",{provider:'KBZPay',amount:4900,reference:'1234567',confirmed:true});
 async function sign(device,status=200){
   await call("otp");
   return call("login",{code,installation:device},status);
 }
 const first=await sign(installation);
 const second=await sign(installation);
 assert.equal((await call("refresh",{token:first.token})).state,"revoked");
 const other=await sign("b".repeat(32));
 clock+=901;await login();
 await sign("c".repeat(32));
 await sign("z".repeat(32),409);
 const token=second.token;
 const list=await call("devices",{token});
 assert.equal(list.devices.length,3);
 assert.equal(list.devices[0].current,1);
 await call("remove",{token,device:list.devices[0].id},404);
 const removed=await call("remove",{token,device:list.devices.find(d=>d.label==="bbbbbb").id});
 assert.equal(removed.devices.length,2);
 assert.equal((await call("refresh",{token:other.token,installation:"b".repeat(32)})).state,"revoked");
 await sign("z".repeat(32));
 assert.equal((await call("admin/reset",{id:sale.id})).removed,3);
 assert.equal((await call("refresh",{token})).state,"revoked");
 clock+=901;
 const fresh=await sign(installation);
 clock+=86400*180;
 assert.equal((await call("refresh",{token:fresh.token})).state,"expired");
 assert.equal((await sign(installation)).state,"active");
});
test("rate limits repeated admin login attempts",async()=>{
 clock+=900;
 for(let i=0;i<5;i++)await call("admin/login",{otp:"bad"},403);
 await login(0,429);
});

test("concurrent admin logins and duplicate sales admit exactly one writer",async()=>{
 clock+=900;
 const otp=await totp(env.ADMIN_TOTP,clock);
 const post=async(path,data,key)=>worker.fetch(new Request('https://local/api/admin/'+path,{
   method:'POST',headers:{'Content-Type':'application/json','X-Code':otp,Authorization:'Bearer '+key},body:JSON.stringify(data)
 }),env);
 const replies=await Promise.all([post('login',{},env.ADMIN_KEY),post('login',{},env.ADMIN_KEY)]);
 assert.deepEqual(replies.map(r=>r.status).sort(),[200,403]);
 const {token}=await replies.find(r=>r.ok).json();
 const sale={provider:'WavePay',email,reference:'DOUBLE-123',amount:9900,confirmed:true};
 const sales=await Promise.all([post('sale',sale,token),post('sale',sale,token)]);
 assert.deepEqual(sales.map(r=>r.status).sort(),[200,409]);
});
test("migration keeps three most recent distinct installations from legacy sessions",()=>{
 const old=new DatabaseSync(':memory:');
 old.exec(readFileSync(new URL('./migrations/0001.sql',import.meta.url),'utf8'));
 for(const [i,id] of ['a','b','c','d','d'].entries()){
   old.prepare('insert into sessions values(?,?,?,?)').run(String(i),email,id,100+i);
 }
 old.exec(readFileSync(new URL('./migrations/0002_security.sql',import.meta.url),'utf8'));
 assert.deepEqual(old.prepare('select digest from sessions order by digest').all().map(r=>r.digest),['1','2','4']);
 old.close();
});

test("D1 cleans bounded batches without cron and keeps active access", async()=>{
 const local=new DatabaseSync(':memory:');
 for(const migration of ['0001','0002_security','0003_expiry']){
   local.exec(readFileSync(new URL('./migrations/'+migration+'.sql',import.meta.url),'utf8'));
 }
 let t=1000;
 local.function('unixepoch',()=>t);
 for(let i=1;i<=11;i++){
   const expiry=i===11?3000:1500;
   local.prepare('INSERT INTO limits VALUES(?,1,?)').run(String(i),expiry);
   local.prepare('INSERT INTO challenges VALUES(?,?,?,0)').run(String(i),'hash',expiry);
   local.prepare('INSERT INTO sessions VALUES(?,?,?,?,?)').run(String(i),String(i),'test',expiry,String(i));
   local.prepare('INSERT INTO admin_sessions VALUES(?,?,?)').run(i,String(i),expiry);
 }
 t=2000;
 for(const remaining of [2,0]){
   local.prepare('INSERT INTO limits VALUES(?,1,2500)').run('fresh'+remaining);
   for(const table of ['limits','challenges','sessions','admin_sessions']){
     assert.equal(local.prepare('SELECT count(*) n FROM '+table+' WHERE expires<2000').get().n,remaining);
     assert.equal(local.prepare('SELECT count(*) n FROM '+table+' WHERE expires=3000').get().n,1);
   }
 }
 local.close();
 assert.doesNotMatch(readFileSync(new URL('./wrangler.toml',import.meta.url),'utf8'),/^\s*crons\s*=/m);
 const health=()=>worker.fetch(new Request('https://local/api/health'),env);
 assert.equal((await (await health()).json()).schema,4);
 db.exec("DROP TRIGGER prune_expired");
 assert.equal((await health()).status,503);
});
test("Brevo routes OTP and limits admin test mail to the configured sender",async()=>{
 const previous=globalThis.fetch;
 const messages=[];
 env.BREVO_API_KEY="test-only";env.MAIL_FROM="owner@example.org";
 let fail=false;
 globalThis.fetch=async(url,opts)=>{
  assert.equal(url,"https://api.brevo.com/v3/smtp/email");
  assert.equal(opts.headers.get("api-key"),"test-only");
  messages.push(JSON.parse(opts.body));return new Response(null,{status:fail?400:201});
 };
 try{
  clock+=3600;
  await login();
  await call("admin/test-mail",{},403,false);
  await call("admin/test-mail",{email:"ignored@example.org"});
  assert.equal(messages[0].to[0].email,env.MAIL_FROM);
  const sale=await call("admin/sale",{email:"brevo@example.org",provider:"WavePay",reference:"BREVO-1",confirmed:true,amount:4789});
  const view=await call("admin/list",{email:"BREVO-1",provider:"WavePay",status:"active"});
  assert.equal(view.rows[0].id,sale.id);
  assert.equal(view.configuration.provider,"Brevo");
  assert.ok(view.methods.some(m=>m.provider==="WavePay" && m.amount>=4789));
  assert.equal((await call("admin/list",{email:"BREVO-1",provider:"KBZPay"})).rows.length,0);
  await call("otp",{email:"brevo@example.org"});
  assert.equal(messages[1].to[0].email,"brevo@example.org");
  assert.match(messages[1].textContent,/\d{6}/);
  fail=true;
  await call("otp",{email:"brevo@example.org"});
  assert.equal(db.prepare("SELECT 1 FROM challenges WHERE email='brevo@example.org'").get(),undefined);
  await call("admin/test-mail",{},502);
 }finally{globalThis.fetch=previous;delete env.BREVO_API_KEY;env.MAIL_FROM="test@example.org"}
});
test("manual sale requires admin, matching email, device secret and one-use code without mail",async()=>{
 clock+=3600;await login();
 delete env.LEGACY_EMAIL_LOGIN;delete env.RESEND_KEY;delete env.BREVO_API_KEY;
 const email="manual@example.org";
 await call("otp",{email},410);
 const p=await call("pair",{email});
 assert.match(p.code,/^KG-[A-F0-9]{4}-[A-F0-9]{4}$/);
 assert.equal(p.key,publicKey.export({format:"der",type:"spki"}).toString("base64"));
 const data={email,deviceCode:p.code,confirmed:true,amount:4200,provider:"KBZPay",reference:"M-202610"};
 await call("admin/sale",data,403,false);
 await call("admin/sale",{...data,email:"other@example.org"},409);
 assert.equal((await call("pair-status",{token:p.token})).state,"waiting");
 const sale=await call("admin/sale",data);
 await call("admin/sale",data,409);
 assert.equal((await call("pair-status",{token:p.token,installation:"z".repeat(32)})).state,"revoked");
 assert.equal((await call("pair-status",{token:p.code})).state,"revoked");
 const grant=await call("pair-status",{token:p.token});
 assert.equal(grant.state,"active");
 const [payload,sig]=grant.receipt.split(".");
 assert(verify("RSA-SHA256",Buffer.from(payload),publicKey,Buffer.from(sig,"base64url")));
 const approve=async(i,status=200)=>{
  const mobile=await call("pair",{email,installation:String(i).repeat(32)});
  return call("admin/approve",{email,deviceCode:mobile.code,id:sale.id,confirmed:true},status);
 };
 await approve(2);await approve(3);
 assert.equal((await approve(4,409)).error,"deviceLimit");
 assert.equal((await call("admin/list",{email})).rows[0].devices,3);
 await call("request-erase",{token:p.token});
 assert.equal(db.prepare("SELECT action FROM audit WHERE sale_id=? ORDER BY id DESC LIMIT 1").get(sale.id).action,"deletion-requested");
 assert.equal((await call("refresh",{token:p.token})).state,"active");
 await call("admin/erase",{id:sale.id,email,confirmed:true});
 assert.equal((await call("refresh",{token:p.token})).state,"revoked");
 assert.equal(db.prepare("SELECT email FROM sales WHERE id=?").get(sale.id).email,null);
});
test("expired or cancelled requests and duplicate transfers cannot activate",async()=>{
 clock+=3600;await login();
 const email="manual2@example.org";
 const p=await call("pair",{email});
 const data={email,deviceCode:p.code,confirmed:true,amount:4200,provider:"KBZPay",reference:"M-202610"};
 assert.equal((await call("admin/sale",data,409)).error,"duplicate");
 await call("cancel-pair",{token:p.token});
 await call("admin/sale",{...data,reference:"M-202611"},409);
 const q=await call("pair",{email});
 clock+=86401;await login();
 await call("admin/sale",{...data,deviceCode:q.code,reference:"M-202611"},409);
 assert.equal((await call("admin/list",{email})).rows.length,0);
});
