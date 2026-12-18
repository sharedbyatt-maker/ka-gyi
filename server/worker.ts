import {base64,encode,receipt,verifyPlay} from "./play.ts";

type Env = {
  SALES_ENABLED?:string, DB:D1Database, ASSETS:Fetcher, ADMIN_KEY:string, ADMIN_TOTP:string,
  OTP_SECRET:string, BREVO_API_KEY?:string, RESEND_KEY:string, MAIL_FROM:string,
  PLAY_CREDENTIALS:string, SIGNING_KEY:string
};
function ready(e:Env){
  const mail=Boolean((e.BREVO_API_KEY ? /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(e.MAIL_FROM||"") : e.RESEND_KEY && e.MAIL_FROM) && e.OTP_SECRET?.length>=32);
  const signing=Boolean(e.SIGNING_KEY?.includes("BEGIN PRIVATE KEY"));
  const play=Boolean(e.PLAY_CREDENTIALS && signing);
  return {mail,signing,play,provider:e.BREVO_API_KEY?"Brevo":e.RESEND_KEY?"Resend":"",sales:mail && signing && e.SALES_ENABLED==="true"};
}
async function sendEmail(e:Env,email:string,subject:string,text:string){
  const brevo=Boolean(e.BREVO_API_KEY);
  const headers=new Headers({"Content-Type":"application/json"});
  if(brevo)headers.set("api-key",e.BREVO_API_KEY!);
  else headers.set("Authorization","Bearer "+e.RESEND_KEY);
  const body=brevo?{sender:{name:"Ka Gyi",email:e.MAIL_FROM},to:[{email}],subject,textContent:text}:
    {from:e.MAIL_FROM,to:[email],subject,text};
  const result=await fetch(brevo?"https://api.brevo.com/v3/smtp/email":"https://api.resend.com/emails",
    {method:"POST",redirect:"error",headers,body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
  return result.ok;
}
const now = () => Math.floor(Date.now()/1000);
const digest = async (s:string) => base64(await crypto.subtle.digest("SHA-256",encode(s)));
function response(value:object,status=200) {
  return Response.json(value,{status,headers:{"Cache-Control":"no-store","X-Content-Type-Options":"nosniff"}});
}
function same(a:string,b:string){
  if(a.length!==b.length)return false;
  let diff=0;
  for(let i=0;i<a.length;i++)diff|=a.charCodeAt(i)^b.charCodeAt(i);
  return diff===0;
}
export async function totp(secret:string,time:number){
  const bits=[...secret].map(c=>"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c).toString(2).padStart(5,"0")).join("");
  const raw = Uint8Array.from(bits.match(/.{8}/g)!,v=>parseInt(v,2));
  const key=await crypto.subtle.importKey("raw",raw,{name:"HMAC",hash:"SHA-1"},false,["sign"]);
  const counter=new DataView(new ArrayBuffer(8));
  counter.setBigUint64(0, BigInt(Math.floor(time/30)));
  const h=new DataView(await crypto.subtle.sign("HMAC",key,counter));
  return String((h.getUint32(h.getUint8(19)&15)&0x7fffffff)%1000000).padStart(6,"0");
}
async function api(req:Request, e:Env, path:string){
  if(req.method!=="POST" || !req.headers.get("content-type")?.startsWith("application/json")) return response({},405);
  if(req.headers.has("Origin") && req.headers.get("Origin")!==new URL(req.url).origin)return response({},403);
  if(Number(req.headers.get("content-length"))>8192)return response({},413);
  const db=e.DB, sql=(s:string,...args:(string|number)[])=>db.prepare(s).bind(...args);
  const fail=(error:string,status=400)=>response({error},status);
  const time=now();
  async function limit(key:string,max:number,window:number){
    const bucket=await digest(key+":"+Math.floor(time/window));
    const row=await sql("INSERT INTO limits VALUES(?,1,?) ON CONFLICT(bucket) DO UPDATE SET hits=hits+1 RETURNING hits",bucket,time+window).first<{hits:number}>();
    return !!row && row.hits<=max;
  }
  const ip=req.headers.get("CF-Connecting-IP") || "local";
  if(!await limit(ip+path,30,60))return fail("slow",429);
  const raw=await req.text();
  if(raw.length>8192)return fail("size");
  let b;
  try{ b=JSON.parse(raw); }catch{return fail("invalid")}
  if(!b || typeof b!=="object")return fail("invalid");
  const email=String(b.email||"").trim().toLowerCase();
  const validEmail=email.length<=254 && /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email);
  if(path.startsWith("admin/")){
    if(!e.ADMIN_KEY || e.ADMIN_KEY.length<32 || !/^[A-Z2-7]{32}$/.test(e.ADMIN_TOTP||""))return fail("denied",403);
    const authorization=req.headers.get("Authorization")||"";
    // Rotating either admin credential also invalidates existing sessions.
    const fingerprint=(token:string)=>digest(JSON.stringify([e.ADMIN_KEY,e.ADMIN_TOTP,token]));
    if(path==="admin/login"){
      if(!await limit("admin-login:"+ip,5,300))return fail("slow",429);
      const code=req.headers.get("X-Code")||"";
      if(!same(authorization,"Bearer "+e.ADMIN_KEY) || !/^\d{6}$/.test(code))return fail("denied",403);
      if(!await limit("admin-otp",12,300))return fail("slow",429);
      const steps=[time,time-30,time+30];
      const codes=await Promise.all(steps.map(t=>totp(e.ADMIN_TOTP,t)));
      const index=codes.findIndex(c=>same(code,c));
      if(index<0)return fail("denied",403);
      const token=base64(crypto.getRandomValues(new Uint8Array(32)).buffer);
      // Only one request can consume this time step, even across isolates.
      const saved=await sql("INSERT OR IGNORE INTO admin_sessions VALUES(?,?,?)",
        Math.floor(steps[index]/30),await fingerprint(token),time+900).run();
      return saved.meta.changes ? response({token,ttl:900}) : fail("used",403);
    }
    if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(authorization))return fail("denied",403);
    const sessionKey=await fingerprint(authorization.slice(7));
    if(!await sql("SELECT 1 FROM admin_sessions WHERE digest=? AND expires>?",sessionKey,time).first())return fail("denied",403);
    if(path==="admin/logout"){
      // Keep the consumed step until expiry to block OTP reuse.
      await sql("UPDATE admin_sessions SET digest=? WHERE digest=?",crypto.randomUUID(),sessionKey).run();
      return response({ok:true});
    }
    if(path==="admin/reset"){
      const result=await sql("DELETE FROM sessions WHERE email=(SELECT email FROM sales WHERE id=? AND active=1)",String(b.id)).run();
      return response({removed:result.meta.changes});
    }
    if(path==="admin/sale"){
      if(!ready(e).sales)return fail("salesDisabled",503);
      const ref=String(b.reference||"").trim().toUpperCase();
      if(!validEmail || !["KBZPay","WavePay"].includes(b.provider) || !/^[0-9A-Z-]{5,64}$/.test(ref) ||
         !Number.isSafeInteger(b.amount) || b.amount<=0 || b.amount>100000000 || b.confirmed!==true)return fail("invalid");
      const id=crypto.randomUUID();
      const result=await sql("INSERT OR IGNORE INTO sales(id,email,provider,reference,amount,created) VALUES(?,?,?,?,?,?)",
        id,email,b.provider,ref,b.amount,time).run();
      return result.meta.changes ? response({id}) : fail("duplicate",409);
    }
    if(path==="admin/revoke"){
      const result=await sql("UPDATE sales SET active=0 WHERE id=? AND active=1",String(b.id)).run();
      return result.meta.changes ? response({ok:true}) : fail("missing",404);
    }
    if(path==="admin/list"){
      const offset=Math.max(0,parseInt(b.offset)||0);
      const provider=["KBZPay","WavePay"].includes(b.provider)?b.provider:"";
      const status=b.status==="active"?1:b.status==="revoked"?0:-1;
      const rows=await sql(`SELECT * FROM sales WHERE (?='' OR email=? OR reference=?)
        AND (?='' OR provider=?) AND (?=-1 OR active=?) ORDER BY created DESC,id LIMIT 101 OFFSET ?`,
        email,email,email.toUpperCase(),provider,provider,status,status,offset).all();
      const daily=await sql(`SELECT date(created,'unixepoch','+390 minutes') AS day, SUM(amount) AS amount
        FROM sales WHERE active=1 AND created>=unixepoch('now','+390 minutes','start of day','-6 days','-390 minutes')
        GROUP BY day ORDER BY day`).all();
      const methods=await sql("SELECT provider,COUNT(*) AS count,SUM(amount) AS amount FROM sales WHERE active=1 GROUP BY provider").all();
      const totals=await db.prepare("SELECT COUNT(*) AS count, COALESCE(SUM(amount),0) AS total, COALESCE(SUM(CASE WHEN date(created,'unixepoch','+390 minutes')=date('now','+390 minutes') THEN amount ELSE 0 END),0) AS today FROM sales WHERE active=1").first();
      const play=await db.prepare("SELECT COUNT(*) AS count FROM purchases WHERE active=1").first();
      return response({rows:rows.results.slice(0,100),more:rows.results.length>100,totals,play,
        daily:daily.results,methods:methods.results,now:time,configuration:ready(e)});
    }
    if(path==="admin/test-mail"){
      if(!ready(e).mail)return fail("mailOffline",503);
      if(!await limit("test-mail",3,900))return fail("slow",429);
      const target=e.BREVO_API_KEY?e.MAIL_FROM:e.MAIL_FROM.match(/<([^>]+)>/)?.[1]||e.MAIL_FROM;
      const ok=await sendEmail(e,target,"Ka Gyi · Email test","Your Ka Gyi admin requested this delivery test. No login code or action is required.").catch(()=>false);
      return ok?response({ok:true}):fail("mailFailed",502);
    }
    return fail("missing",404);
  }
  const active=(address:string)=>sql("SELECT 1 FROM sales WHERE email=? AND active=1 LIMIT 1",address).first();
  const installation=String(b.installation||"");
  if(path==="otp" || path==="login" || path==="erase"){
    if(!validEmail || !e.OTP_SECRET || e.OTP_SECRET.length<32)return fail("invalid");
    const purpose=path==="erase" || (path==="otp" && b.erase===true) ? "erase":"login";
    const hash=(code:string)=>digest(JSON.stringify([e.OTP_SECRET,email,purpose,code]));
    if(path==="otp"){
      if(!ready(e).mail)return fail("mailOffline",503);
      if(!await limit("mail:"+email,3,900) || !await limit("send:"+ip,8,900))return fail("slow",429);
      const account=await sql("SELECT 1 FROM sales WHERE email=? LIMIT 1",email).first();
      if(account){
        const code=String(crypto.getRandomValues(new Uint32Array(1))[0]%1000000).padStart(6,"0");
        await sql("INSERT OR REPLACE INTO challenges VALUES(?,?,?,0)",email,await hash(code),time+600).run();
        const sent=await sendEmail(e,email,"Ka Gyi • "+purpose,
          "Ka Gyi "+purpose+" code: "+code+". Valid for 10 minutes. Never share this code.").catch(()=>false);
        if(!sent){
          await sql("DELETE FROM challenges WHERE email=? AND digest=?",email,await hash(code)).run();
          console.error("Mail delivery failed");
        }
      }
      return response({ok:true});
    }
    if(!/^\d{6}$/.test(b.code))return fail("code");
    const attempt=await sql("UPDATE challenges SET tries=tries+1 WHERE email=? AND expires>? AND tries<5 RETURNING digest",email,time).first<{digest:string}>();
    if(!attempt || !same(attempt.digest,await hash(String(b.code))))return fail("code",403);
    const used=await sql("DELETE FROM challenges WHERE email=? AND digest=?",email,attempt.digest).run();
    if(!used.meta.changes)return fail("code",403);
    if(path==="erase"){
      await db.batch([sql("DELETE FROM sessions WHERE email=?",email),sql("UPDATE sales SET email=NULL,active=0 WHERE email=?",email)]);
      return response({ok:true});
    }
  }
  if(!/^[A-Za-z0-9_-]{22,80}$/.test(installation))return fail("device");
  const grant=(source:string)=>receipt(source,installation,e.SIGNING_KEY);
  if(path==="login"){
    if(!await active(email))return response({state:"revoked"});
    const token=base64(crypto.getRandomValues(new Uint8Array(32)).buffer);
    const signed=await grant("parent");
    // Count and reserve within one SQLite statement. A repeat login rotates the token.
    const saved=await sql(`INSERT INTO sessions(digest,email,installation,expires,device_id)
      SELECT ?,?,?,?,lower(hex(randomblob(16))) WHERE EXISTS(SELECT 1 FROM sales WHERE email=? AND active=1)
      AND (SELECT count(*) FROM sessions WHERE email=? AND expires>? AND installation<>?) < 3
      ON CONFLICT(email,installation) DO UPDATE SET digest=excluded.digest,expires=excluded.expires,device_id=excluded.device_id`,
      await digest(token),email,installation,time+86400*180,email,email,time,installation).run();
    if(!saved.meta.changes)return fail("deviceLimit",409);
    return response({token,receipt:signed,state:"active"});
  }
  if(["refresh","logout","devices","remove"].includes(path)){
    const id=await digest(String(b.token));
    if(path==="logout"){
      await sql("DELETE FROM sessions WHERE digest=? AND installation=?",id,installation).run();
      return response({ok:true});
    }
    const session=await sql("SELECT email,expires FROM sessions WHERE digest=? AND installation=?",id,installation).first<{email:string,expires:number}>();
    if(!session || !await active(session.email))return response({state:"revoked"});
    if(session.expires<=time)return response({state:"expired"});
    if(path==="refresh"){
      const renewed=await sql("UPDATE sessions SET expires=? WHERE digest=? AND expires>?",time+86400*180,id,time).run();
      if(!renewed.meta.changes)return response({state:"revoked"});
      return response({state:"active",receipt:await grant("parent")});
    }
    if(path==="remove"){
      if(!/^[a-f0-9]{32}$/.test(b.device))return fail("device");
      const removed=await sql(`DELETE FROM sessions WHERE device_id=?
        AND installation<>? AND email=(SELECT email FROM sessions WHERE digest=? AND expires>?)`,
        b.device,installation,id,time).run();
      if(!removed.meta.changes)return fail("missing",404);
    }
    const list=await sql(`SELECT device_id AS id,substr(installation,-6) AS label,
      installation=? AS current,expires-15552000 AS lastSeen FROM sessions
      WHERE email=? AND expires>? ORDER BY current DESC,expires DESC`,installation,session.email,time).all();
    return response({state:"active",devices:list.results});
  }
  if(path==="play"){
    const token=String(b.token);
    const id=await digest(token);

    const state=await verifyPlay(token,e.PLAY_CREDENTIALS,async(order,valid)=>{
      await sql("INSERT OR REPLACE INTO purchases VALUES(?,?,?,?)",id,order,time,valid?1:0).run();
    });
    return response({state,receipt:state==="active"?await grant("play"):undefined});
  }
  return fail("missing",404);
}
export default {
  async fetch(req:Request,e:Env) {
    const path=new URL(req.url).pathname;
    if(path==="/api/health" && req.method==="GET"){
      try{
        await e.DB.prepare("SELECT sessions.device_id FROM sessions,admin_sessions,sales,purchases,challenges,limits,audit LIMIT 0").all();
        if(!await e.DB.prepare("SELECT 1 FROM sqlite_master WHERE type='trigger' AND name='prune_expired'").first())return response({ok:false},503);
        return response({service:"ka-gyi",schema:3,ok:true});
      }catch{return response({ok:false},503)}
    }
    if(!path.startsWith("/api/"))return e.ASSETS.fetch(req);
    try {return await api(req,e,path.slice(5))}
    catch {return response({error:"unavailable"},503)}
  },
};
