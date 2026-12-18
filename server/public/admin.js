const el=id=>document.getElementById(id);
let offset=0, rows=[],busy=false;
let session="",timer,expires=0;
function lock(){
 session="";clearInterval(timer);rows=[];offset=0;
 el("key").value="";el("mfa").value="";el("filter").value="";
 el("sales").hidden=true;el("login").hidden=false;
 document.querySelector("tbody").replaceChildren();el("totals").replaceChildren();
 el("create").reset();
}
async function request(path,data){
 const headers={"Content-Type":"application/json",Authorization:"Bearer "+session};
 if(path==="login"){
   headers.Authorization="Bearer "+el("key").value;
   headers["X-Code"]=el("mfa").value;
 }
 const res=await fetch("/api/admin/"+path,{method:"POST",headers,body:JSON.stringify(data)});
 const result=await res.json();
 if(!res.ok){
   if(res.status===403 && path!=="login")lock();
   throw Error(({denied:"Sign in with the current code",used:"Code already used. Wait for a new code.",
    slow:"Too many attempts. Try again later.",duplicate:"Already recorded. Check the transaction ID."})[result.error]||"Request failed");
 }
 if(path!=="login" && (session==="" || headers.Authorization!=="Bearer "+session))throw Error("Session ended");
 return result;
}
async function run(fn){
 if(busy)return;
 busy=true;
 el("msg").textContent="Working…";
 try{el("msg").textContent=(await fn())||"Updated"}
 catch(err){el("msg").textContent=err.message}
 finally{busy=false}
}
async function update(path,data,success){
 let result;
 try{result=await request(path,data)}
 catch(e){
   if(e instanceof TypeError || e instanceof SyntaxError)return "Result unknown. Check the transaction before retrying.";
   throw e;
 }
 if(path==="sale"){el("create").reset();el("filter").value="";offset=0}
 const text=success+(result.removed===undefined?"":" "+result.removed);
 try{await list();return text}
 catch{return text+". Refresh failed. Do not submit again."}
}
function cell(tag,text){const c=document.createElement(tag);c.textContent=text;return c}
async function list(){
 const v=await request("list",{email:el("filter").value,offset});
 el("sales").hidden=false;
 const cfg=v.configuration;
 el("activate").disabled=!cfg.sales;
 el("configuration").textContent=[
   cfg.sales?"Sales enabled":"Sales paused",
   "Email: "+(cfg.mail?"configured":"not configured"),
   "Signing: "+(cfg.signing?"configured":"not configured"),
   "Play: "+(cfg.play?"configured":"not configured")
 ].join(" · ");
 el("totals").replaceChildren(...[["Today · MMK",v.totals.today],["Active sales · MMK",v.totals.total],["Local sales · active",v.totals.count],["Play · last verified",v.play.count]].map(([label,value])=>{
 const box=cell("div",label);box.append(cell("strong",value.toLocaleString()));return box;
 }));
 rows=v.rows.map(s=>[new Date(s.created*1000).toISOString(),s.email||"Deleted",s.provider,s.reference,s.amount,s.active?"Active":"Revoked"]);
 document.querySelector("tbody").replaceChildren(...rows.map((row,i)=>{
 const tr=document.createElement("tr");tr.append(...row.map(x=>cell("td",x)));
 if(v.rows[i].active){
 const button=cell("button","Revoke");button.className="danger";
 button.onclick=()=>{if(confirm("Revoke "+row[3]+" for "+row[1]+"?"))run(()=>update("revoke",{id:v.rows[i].id},"Revoked"))};
 tr.lastChild.replaceChildren(button);
 const reset=cell("button","Reset devices");
 reset.onclick=()=>{if(confirm("Sign out every parent device for "+row[1]+"?"))run(()=>update("reset",{id:v.rows[i].id},"Devices removed:"))};
 const td=cell("td","");td.append(reset);tr.append(td);
 }
 return tr;
 }));
 el("prev").disabled=!offset;el("next").disabled=rows.length<100;
}
el("refresh").onclick=()=>run(list);
el("signin").onclick=()=>run(async()=>{
 const result=await request("login",{});
 session=result.token;expires=Date.now()+result.ttl*1000;
 el("key").value="";el("mfa").value="";
 el("sales").hidden=false;el("login").hidden=true;
 timer=setInterval(()=>{
   const left=Math.ceil((expires-Date.now())/1000);
   if(left<=0){lock();el("msg").textContent="Session ended";return}
   el("remaining").textContent="Session · "+Math.floor(left/60)+":"+String(left%60).padStart(2,"0");
 },1000);
 await list();
});
el("exit").onclick=()=>{
 if(session)request("logout",{}).catch(()=>{});
 lock();el("msg").textContent="Signed out locally";
};
window.addEventListener("pagehide",lock);
el("next").onclick=()=>run(()=>{offset+=100;return list()});
el("prev").onclick=()=>run(()=>{offset=Math.max(0,offset-100);return list()});
el("create").onsubmit=e=>{
 e.preventDefault();const data=Object.fromEntries(new FormData(e.target));data.amount=Number(data.amount);data.confirmed=data.confirmed==="on";
 if(confirm("Activate "+data.email+" for "+data.amount+" MMK?"))run(()=>update("sale",data,"Sale saved"));
};
el("search").onsubmit=e=>{e.preventDefault();offset=0;run(list)};
el("csv").onclick=()=>{
 const csv=[["UTC","Parent","Method","Transaction","MMK","Status"],...rows].map(row=>row.map(v=>'"'+String(v).replace(/^[=+@-]/,"'$&").replaceAll('"','""')+'"').join(",")).join("\r\n");
 const a=document.createElement("a");a.href=URL.createObjectURL(new Blob(["\ufeff",csv],{type:"text/csv"}));
 a.download="ka-gyi-sales.csv";a.click();setTimeout(()=>URL.revokeObjectURL(a.href),500);
};
