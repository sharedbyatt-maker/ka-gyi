import {test} from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import {generateKeyPairSync,verify} from 'node:crypto';
import worker,{totp} from './worker.ts';
const db=new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('./migrations/0001.sql',import.meta.url),'utf8'));
function prepare(query){
 const s=db.prepare(query);
 let args=[];
 return {bind(...values){args=values;return this},first:()=>s.get(...args),run:()=>({meta:s.run(...args)}),all:()=>({results:s.all(...args)})};
}
const {privateKey,publicKey}=generateKeyPairSync("rsa",{modulusLength:2048});
const pem=privateKey.export({format:"pem",type:"pkcs8"});
const env={DB:{prepare,batch:statements=>statements.map(s=>s.run())},SIGNING_KEY:pem,ADMIN_KEY:'a'.repeat(35),ADMIN_TOTP:'B'.repeat(32),OTP_SECRET:'c'.repeat(40),PLAY_CREDENTIALS:JSON.stringify({private_key:pem,client_email:"test@example.org"})};
const email="test@example.org",installation='d'.repeat(32);
let code,state=0,ack=0;
globalThis.fetch=async(url,opts)=>{
 if(url.includes("resend.com")){code=JSON.parse(opts.body).text.match(/\d{6}/)[0];return Response.json({})}
 if(url.includes('oauth2.'))return Response.json({access_token:'test'});
 if(url.endsWith(':acknowledge')){ack++;return Response.json({})}
 if(!url.includes('androidpublisher'))throw Error();
 return Response.json({purchaseState:state,orderId:'123',acknowledgementState:0,consumptionState:0});
};
async function call(path,body={},status=200,auth=true){
 const req=new Request("https://local/api/"+path,{method:"POST",headers:{"content-type":"application/json",Authorization:"Bearer "+env.ADMIN_KEY,"X-Code":auth?await totp(env.ADMIN_TOTP,Date.now()/1000):"bad"},body:JSON.stringify({email,installation,...body})});
 const r=await worker.fetch(req,env); const v=await r.json();
 assert.equal(r.status,status,path+" "+JSON.stringify(v));return v;
}
test('Admin MFA, duplicate sales, OTP replay, device binding, revoke, delete',async()=>{
 const data={provider:"WavePay",amount:9900,reference:"abcde",confirmed:true};
 await call("admin/sale",data,403,false);
 await call("admin/sale",{...data,confirmed:false},400);
 const sale=await call("admin/sale",data);
 await call("admin/sale",data,409);
 assert.equal((await call("admin/list")).totals.total,9900);
 await call("otp");
 await call("erase",{code},403);
 const login=await call("login",{code});
 await call("login",{code},403);
 const [body,sig]=login.receipt.split(".");
 assert.ok(verify("SHA256",Buffer.from(body),publicKey,Buffer.from(sig,"base64url")));
 assert.equal(JSON.parse(Buffer.from(body,'base64url')).installation,installation);
 const token=login.token;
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
