const el=id=>document.getElementById(id);
const paths={
 lock:"M5 10h14v11H5z M8 10V7a4 4 0 0 1 8 0v3 M12 14v3",
 arrow:"M4 12h16m-6-6 6 6-6 6",grid:"M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
 wallet:"M20 8H5a2 2 0 0 1 0-4h13v4M3 6v12a2 2 0 0 0 2 2h15V8m0 4h-5v4h5",
 sliders:"M4 6h7m4 0h5M4 17h3m4 0h9M11 4h4v4h-4zM7 15h4v4H7z",
 clock:"M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 7v5l3 2",
 exit:"M10 4H4v16h6M10 12h11m-5-5 5 5-5 5",refresh:"M20 10a8 8 0 1 0-1 6M20 4v6h-6",
 plus:"M12 4v16M4 12h16",download:"M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5",
 chart:"M4 20V10m8 10V4m8 16v-7",play:"M5 3v18l15-9z",check:"M4 12l5 5L20 6"
};
function icon(name){
 const i=document.createElement('i');
 i.innerHTML='<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[name]+'"/></svg>';
 return i;
}
document.querySelectorAll('[data-icon]').forEach(i=>i.replaceWith(icon(i.dataset.icon)));
let offset=0,rows=[],busy=false,session="",timer,expires=0,toast,page="overview",query={};
const money=n=>Number(n).toLocaleString("en-US");
let snapshot=null,latest=null,loadedAt=0,readId=0,reading=null;
const formats=new Map();
function when(date,options){
 const key=JSON.stringify(options);
 if(!formats.has(key))formats.set(key,new Intl.DateTimeFormat("en-GB",{timeZone:"Asia/Yangon",...options}));
 return formats.get(key).format(date);
}
function stopRead(){
 readId++;reading?.abort();reading=null;
 el("refresh").removeAttribute("aria-busy");
}
const dayLabel=date=>when(date,{day:"numeric",month:"short"});
const hhmm=date=>when(date,{hour:"2-digit",minute:"2-digit"});
function message(text){
 clearTimeout(toast);
 el("msg").textContent=text||"";
 if(el("editor").open)el("formMessage").textContent=text||"";
 if(text)toast=setTimeout(()=>el("msg").textContent="",6500);
}
function lock(){
 stopRead();snapshot=latest=null;loadedAt=0;
 session="";clearInterval(timer);rows=[];offset=0;query={};page="overview";
 el("editor").close();el("sales").hidden=true;el("login").hidden=false;
 for(const id of ["auth","search","create"])el(id).reset();
 for(const id of ["totals","methods","chart","sum","services","updated","formMessage","remaining"])el(id).replaceChildren();
 document.querySelector("tbody").replaceChildren();
 el("add").disabled=el("activate").disabled=true;canApprove=false;existing=null;
 message("");
}
async function request(path,data,signal){
 const headers={"Content-Type":"application/json",Authorization:"Bearer "+session};
 if(path==="login"){
   headers.Authorization="Bearer "+el("key").value;
   headers["X-Code"]=el("mfa").value;
 }
 const res=await fetch("/api/admin/"+path,{method:"POST",headers,signal,body:JSON.stringify(data)});
 const result=await res.json();
 if(signal?.aborted)throw Error("Cancelled");
 if(!res.ok){
   if(res.status===403 && path!=="login")lock();
   throw Error(({denied:"Sign in with the current code",used:"Code already used. Wait for a new code.",
    slow:"Too many attempts. Try again later.",pairCode:"Check the device code, expiry and matching email.",pairExpired:"Request a new code.",alreadyActive:"Already active. Use Approve device on the original sale.",inactiveSale:"Original sale is no longer active.",deviceLimit:"Three devices in use. Remove an old device first.",mailFailed:"Delivery request failed. Check the sender and provider key.",mailOffline:"Email is not configured.",salesDisabled:"Sales are paused.",duplicate:"Already recorded. Check the transaction ID."})[result.error]||"Request failed");
 }
 if(path!=="login" && (session==="" || headers.Authorization!=="Bearer "+session))throw Error("Session ended");
 return result;
}
async function run(fn){
 if(busy){message("Saving…");return}
 stopRead();busy=true;message("");document.body.setAttribute("aria-busy","true");
 el("activate").disabled=el("add").disabled=el("signin").disabled=true;
 if(el("editor").open)el("formMessage").textContent="Saving…";
 else if(session)message("Saving…");
 try{const result=await fn();if(result)message(result)}
 catch(e){message(e.message)}
 finally{busy=false;el("signin").disabled=false;el("activate").disabled=el("add").disabled=!canApprove;document.body.removeAttribute("aria-busy")}
}
async function update(path,data,success){
 let result;
 try{result=await request(path,data)}
 catch(e){
  if(e instanceof TypeError||e instanceof SyntaxError)return "Result unknown. Check the transaction before retrying.";
  throw e;
 }
 if(path==="sale"||path==="approve"){el("editor").close();el("create").reset();el("search").reset()}
 const text=success+(result.removed===undefined?"":" "+result.removed);
 loadedAt=0;
 try{
  if(path==="sale")page="payments";
  await list(page,0,{},true);
  return text;
 }
 catch{return text+". Refresh failed. Do not submit again."}
}
function cell(tag,text,cls=""){const c=document.createElement(tag);c.textContent=text;c.className=cls;return c}
function renderOverview(v){
 const metrics=[["Today",v.totals.today,"wallet"],["Total revenue",v.totals.total,"chart"],["Active local sales",v.totals.count,"check"],["Verified Play orders",v.play.count,"play"]];
 el("totals").replaceChildren(...metrics.map(([title,value,symbol],idx)=>{
  const box=cell("div","","metric"),label=cell("div",title,"between"),n=cell("strong",money(value));
  label.append(icon(symbol));if(idx<2)n.append(cell("small","MMK"));box.append(label,n);return box;
 }));
 const days=Array.from({length:7},(_,i)=>(v.now-(6-i)*86400)*1000);
 const amounts=days.map(d=>v.daily.find(x=>x.day===new Date(d+23400000).toISOString().slice(0,10))?.amount||0);
 const peak=Math.max(...amounts);
 el("range").textContent=dayLabel(days[0])+" – "+dayLabel(days[6])+" · MMT";
 el("sum").textContent=money(amounts.reduce((a,b)=>a+b,0));el("sum").append(cell("small","MMK"));
 el("noChart").hidden=peak>0;
 el("chart").replaceChildren(...days.map((d,i)=>{
  const holder=cell("div","","day"),bar=cell("div","","barValue"),tip=money(amounts[i])+" MMK";
  bar.style.height=(peak?amounts[i]/peak*86:0)+"%";holder.tabIndex=0;
  holder.setAttribute("aria-label",dayLabel(d)+" "+tip);
  holder.append(bar,cell("span",when(d,{weekday:"short"})),cell("em",tip));return holder;
 }));
 el("methods").replaceChildren(...["KBZPay","WavePay"].map(name=>{
  const m=v.methods.find(x=>x.provider===name)||{count:0,amount:0};
  const pct=v.totals.total?Math.round(100*m.amount/v.totals.total):0;
  const box=cell("div","","method"),row=cell("div",name,"between"),track=cell("div","","track"),bar=cell("div","");
  row.append(cell("strong",money(m.amount)+" MMK"));bar.style.width=pct+"%";track.append(bar);
  box.append(row,track,cell("small",money(m.count)+" payments · "+pct+"% of revenue"));return box;
 }));
}
let canApprove=false,existing=null;
function config(cfg){
 canApprove=cfg.sales;
 el("add").disabled=el("activate").disabled=busy||!cfg.sales;
 el("notice").hidden=cfg.sales||page==="setup";
 el("configuration").textContent="Sales paused · Device approvals disabled.";
 const services=[["Manual sales",cfg.sales,"Enabled","Paused"],["Device approval",cfg.sales,"Enabled","Paused"],["Receipt signing",cfg.signing],["Google Play",cfg.play]];
 el("services").replaceChildren(...services.map(([label,on,yes="Configured",no="Not configured"])=>{
   const item=cell("div",label,"service");item.append(cell("span",on?yes:no,on?"badge good":"badge off"));return item;
 }));
}
function renderRow(s,i){
 const tr=cell("tr",""),date=s.created*1000;
 const fields=[dayLabel(date)+" "+new Date(date+23400000).getUTCFullYear()+" · "+hhmm(date),s.email||"Deleted",s.provider,s.reference,money(s.amount)+" MMK","",""];
 const heads=document.querySelectorAll("th");
 const cells=fields.map((text,j)=>{const item=cell("td",text);item.dataset.title=heads[j].textContent;return item});
 cells[5].append(cell("span",s.active?"Active":"Revoked",s.active?"badge good":"badge"));
 if(s.active){
  const tools=cell("div",""),revoke=cell("button","Revoke","danger"),reset=cell("button","Reset devices","light");
  revoke.onclick=()=>{if(confirm("Revoke "+s.reference+" for "+s.email+"?"))run(()=>update("revoke",{id:s.id},"Revoked"))};
  reset.onclick=()=>{if(confirm("Sign out every parent device for "+s.email+"?"))run(()=>update("reset",{id:s.id},"Devices removed:"))};
  const approve=cell("button","Approve device · "+(s.devices||0)+"/3");
  approve.disabled=!canApprove;
  approve.onclick=()=>openEditor(s);
  tools.append(approve,reset,revoke);cells[6].append(tools);
 }else cells[6].textContent="—";
 if(s.deletion_requested && s.email){
  const erase=cell("button","Review deletion","danger");
  erase.onclick=()=>{if(prompt("Verify ownership through the original contact first. This permanently removes ALL parent access and email. Type the verified email to confirm.")===s.email)
    run(()=>update("erase",{id:s.id,email:s.email,confirmed:true},"Parent access deleted"))};
  cells[6].append(erase);
 }
 tr.append(...cells);return tr;
}
async function list(target=page,start=offset,filters=query,afterWrite=false){
 stopRead();
 const id=readId, draft=["filter","method","status"].map(k=>el(k).value);
 reading=new AbortController();
 el("refresh").setAttribute("aria-busy","true");
 try{
  const v=await request("list",{...filters,offset:start},reading.signal);
  if(id!==readId)return;
  latest=v;
  if(!start&&!filters.email&&!filters.provider&&!filters.status){
   snapshot=v;loadedAt=Date.now();
  }
  const inputs=["filter","method","status"].map(k=>el(k).value);
  show(afterWrite?page:target,start,filters,v);
  if(!afterWrite && inputs.some((x,i)=>x!==draft[i])){
   ["filter","method","status"].forEach((k,i)=>el(k).value=inputs[i]);
  }
  return true;
 }catch(err){if(id===readId)throw err}
 finally{if(id===readId)stopRead()}
}
function show(target,start,filters,v){
 const overview=target==="overview",payments=target==="payments";
 page=target;offset=start;query=filters;
 document.querySelectorAll("nav button").forEach(b=>b.setAttribute("aria-current",b.dataset.page===page?"page":"false"));
 el("heading").textContent=overview?"Sales overview":payments?"Local payments":"Service setup";
 el("subtitle").textContent=overview?"အရောင်းစာရင်း":payments?"ငွေပေးချေမှုမှတ်တမ်း":"စနစ်ဆက်တင်များ";
 el("overview").hidden=!overview;el("ledger").hidden=page==="setup";el("setup").hidden=page!=="setup";
 el("all").hidden=!overview;el("ledgerTitle").textContent=overview?"Recent payments":"Transactions";
 for(const id of ["csv","search","pager"])el(id).hidden=!payments;
 el("filter").value=query.email||"";el("method").value=query.provider||"";el("status").value=query.status||"";
 config(latest.configuration);
 if(overview)renderOverview(latest);
 if(page==="setup")return;
 rows=v.rows.map(s=>[new Date(s.created*1000).toISOString(),s.email||"Deleted",s.provider,s.reference,s.amount,s.active?"Active":"Revoked"]);
 document.querySelector("tbody").replaceChildren(...v.rows.slice(0,overview?5:100).map(renderRow));
 el("empty").hidden=!!rows.length;el("empty").querySelector("h3").textContent=payments?"No matching payments":"No payments yet";
 el("empty").querySelector("p").textContent=payments?"Try clearing the filters.":"Recorded payments will appear here.";
 el("page").textContent="Page "+(offset/100+1)+" · "+rows.length+" records";
 el("prev").disabled=!offset;el("next").disabled=!v.more;el("csv").disabled=!rows.length;
 el("updated").textContent="Updated "+hhmm(v.now*1000)+" MMT";
}
async function refresh(start=offset,filters=query,explicit=false){
 if(busy){message("Saving…");return}
 message("");
 try{
  if(await list(page,start,filters) && explicit)message("Sales refreshed");
 }catch(e){message(e.message)}
}
function navigate(target){
 if(!session||!snapshot)return;
 if(!busy)stopRead();
 show(target,0,{},snapshot);
 window.scrollTo(0,0);
 if(!busy && Date.now()-loadedAt>30000)refresh();
}
document.querySelectorAll("nav button").forEach(b=>b.onclick=()=>navigate(b.dataset.page));
el("all").onclick=()=>navigate("payments");el("review").onclick=()=>navigate("setup");
el("refresh").onclick=()=>refresh(offset,query,true);
function tick(){
 const left=Math.ceil((expires-Date.now())/1000);
 if(left<=0){lock();message("Session ended");return}
 el("remaining").textContent=Math.floor(left/60)+":"+String(left%60).padStart(2,"0");
}
el("auth").onsubmit=e=>{
 e.preventDefault();run(async()=>{
  const result=await request("login",{});
  session=result.token;expires=Date.now()+result.ttl*1000;
  el("auth").reset();el("login").hidden=true;
  timer=setInterval(tick,1000);tick();
  try{await list()}catch(err){lock();throw err}
  if(session)el("sales").hidden=false;
 });
};
el("exit").onclick=()=>{if(session)request("logout",{}).catch(()=>{});lock();message("Signed out locally")};
window.addEventListener("pagehide",lock);
document.addEventListener("visibilitychange",()=>{if(session)tick()});
el("next").onclick=()=>refresh(offset+100);
el("prev").onclick=()=>refresh(Math.max(0,offset-100));
function openEditor(s){
 if(busy||!canApprove)return;
 stopRead();
 existing=s;
 const form=el("create");form.reset();
 form.elements.email.readOnly=!!s;
 form.elements.email.value=s?.email||"";
 el("paymentFields").hidden=!!s;
 el("paymentFields").querySelectorAll("input,select").forEach(f=>f.disabled=!!s);
 el("dialogTitle").textContent=s?"Approve another device":"Activate lifetime access";
 el("confirmText").textContent=s?"I verified the owner through the original contact and payment record.":"ငွေဝင်ကြောင်းနှင့် မိဘ၏ကုဒ်ကို စစ်ပြီးပါပြီ";
 el("activate").textContent=s?"Approve device":"Activate access";
 el("formMessage").textContent="";el("editor").showModal();
}
el("add").onclick=()=>openEditor(null);
el("close").onclick=()=>el("editor").close();
el("create").onsubmit=e=>{
 e.preventDefault();const data=Object.fromEntries(new FormData(e.target));data.amount=Number(data.amount);data.confirmed=data.confirmed==="on";
 if(existing){
   if(confirm("Approve "+data.deviceCode+" for "+existing.email+" without a new payment?"))
     run(()=>update("approve",{email:existing.email,id:existing.id,deviceCode:data.deviceCode,confirmed:data.confirmed},"Device approved"));
   return;
 }
 if(confirm("Activate "+data.deviceCode+" · "+data.email+" for "+money(data.amount)+" MMK via "+data.provider+" · "+data.reference+"?"))run(()=>update("sale",data,"Sale saved"));
};
el("search").onsubmit=e=>{e.preventDefault();refresh(0,{email:el("filter").value.trim(),provider:el("method").value,status:el("status").value})};
el("clear").onclick=()=>navigate("payments");
el("csv").onclick=()=>{
 const csv=[["UTC","Parent","Method","Transaction","MMK","Status"],...rows].map(row=>row.map(v=>'"'+String(v).replace(/^[=+@-]/,"'$&").replaceAll('"','""')+'"').join(",")).join("\r\n");
 const a=document.createElement("a");a.href=URL.createObjectURL(new Blob(["\ufeff",csv],{type:"text/csv"}));
 a.download="ka-gyi-sales.csv";a.click();setTimeout(()=>URL.revokeObjectURL(a.href),500);
};
