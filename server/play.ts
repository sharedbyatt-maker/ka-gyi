export const product = "ka_gyi_lifetime_unlock";
export const encode = (v: string) => new TextEncoder().encode(v);
export function base64(bytes: ArrayBuffer) {
  return btoa(String.fromCharCode(...new Uint8Array(bytes))).replaceAll("+","-").replaceAll("/","_").replace(/=+$/, "");
}
const pack = (value: unknown) => base64(encode(JSON.stringify(value)).buffer);
export async function sign(body: string, pem: string) {
  const bytes = Uint8Array.from(atob(pem.replace(/-----.*?-----|\s/g,"")), c=>c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8",bytes,{name:"RSASSA-PKCS1-v1_5",hash:"SHA-256"},false,["sign"]);
  return body+"."+base64(await crypto.subtle.sign("RSASSA-PKCS1-v1_5",key,encode(body)));
}
export function receipt(source: string,installation: string,key: string) {
  return sign(pack({source,product,installation,iat:Date.now()}),key);
}

let access = "", expiry = 0;
async function bearer(credentials: string) {
  const now = Math.floor(Date.now()/1000);
  if (access && expiry > now) return access;
  const {client_email,private_key} = JSON.parse(credentials);
  const url = "https://oauth2.googleapis.com/token";
  const assertion = await sign(pack({alg:"RS256",typ:"JWT"})+"."+pack({
    iss:client_email,scope:"https://www.googleapis.com/auth/androidpublisher",
    aud:url,iat:now,exp:now+3600
  }),private_key);
  const r = await fetch(url,{method:"POST",body:new URLSearchParams({
    grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer",assertion
  })});
  if(!r.ok) throw Error("oauth");
  const data = await r.json() as {access_token:string};
  access = data.access_token;
  expiry = now+3300;
  return access;
}

export async function verifyPlay(token:string,credentials:string,record:(id:string,active:boolean)=>Promise<void>) {
  if (!/^[A-Za-z0-9_.:-]{16,2048}$/.test(token)) throw Error("invalid");
  const headers = {Authorization:"Bearer "+await bearer(credentials),"Content-Type":"application/json"};
  const url = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.kagyi.ka_gyi/purchases/products/"+product+"/tokens/"+encodeURIComponent(token);
  const r = await fetch(url,{headers});
  if (!r.ok) throw Error("store");
  const data = await r.json() as {orderId?:string,purchaseState:number,acknowledgementState:number,consumptionState:number};
  if (data.purchaseState===2) return "pending";
  if (data.purchaseState!==0 && data.purchaseState!==1) throw Error("unknown");
  const valid = data.purchaseState===0 && data.consumptionState===0;
  if (!valid) {
    await record(data.orderId || "",false);
    return "revoked";
  }
  if (data.acknowledgementState===0) {
    const ack=await fetch(url+":acknowledge",{method:"POST",headers,body:"{}"});
    if(!ack.ok) throw Error("ack");
  } else if (data.acknowledgementState!==1) throw Error("status");
  await record(data.orderId || "",true);
  return "active";
}
