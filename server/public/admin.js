const el=id=>document.getElementById(id);
let offset=0, rows=[],busy=false;
async function request(path,data){
 const res=await fetch("/api/admin/"+path,{method:"POST",headers:{
 "Content-Type":"application/json","X-Code":el("mfa").value,Authorization:"Bearer "+el("key").value},body:JSON.stringify(data)});
 const result=await res.json();
 if(!res.ok)throw Error(result.error==="denied"?"Check key and current authenticator code":result.error);
 return result;
}
async function run(fn){
 if(busy)return;
 busy=true;
 el("msg").textContent="Working…";
 try{await fn();el("msg").textContent="Updated"}
 catch(err){el("msg").textContent=err.message}
 finally{busy=false}
}
function cell(tag,text){const c=document.createElement(tag);c.textContent=text;return c}
async function list(){
 const v=await request("list",{email:el("filter").value,offset});
 el("sales").hidden=false;
 el("totals").replaceChildren(...[["Today · MMK",v.totals.today],["Active sales · MMK",v.totals.total],["Local sales · active",v.totals.count],["Play · last verified",v.play.count]].map(([label,value])=>{
 const box=cell("div",label);box.append(cell("strong",value.toLocaleString()));return box;
 }));
 rows=v.rows.map(s=>[new Date(s.created*1000).toISOString(),s.email||"Deleted",s.provider,s.reference,s.amount,s.active?"Active":"Revoked"]);
 document.querySelector("tbody").replaceChildren(...rows.map((row,i)=>{
 const tr=document.createElement("tr");tr.append(...row.map(x=>cell("td",x)));
 if(v.rows[i].active){
 const button=cell("button","Revoke");button.className="danger";
 button.onclick=()=>{if(confirm("Revoke "+row[3]+" for "+row[1]+"?"))run(async()=>{await request("revoke",{id:v.rows[i].id});await list()})};
 tr.lastChild.replaceChildren(button);
 }
 return tr;
 }));
 el("prev").disabled=!offset;el("next").disabled=rows.length<100;
}
el("refresh").onclick=()=>run(list);
el("exit").onclick=()=>{el("key").value="";el("mfa").value="";location.reload()};
el("next").onclick=()=>run(()=>{offset+=100;return list()});
el("prev").onclick=()=>run(()=>{offset=Math.max(0,offset-100);return list()});
el("create").onsubmit=e=>{
 e.preventDefault();const data=Object.fromEntries(new FormData(e.target));data.amount=Number(data.amount);data.confirmed=data.confirmed==="on";
 if(confirm("Activate "+data.email+" for "+data.amount+" MMK?"))run(async()=>{
 await request("sale",data);e.target.reset();el("filter").value="";offset=0;await list();
 });
};
el("search").onsubmit=e=>{e.preventDefault();offset=0;run(list)};
el("csv").onclick=()=>{
 const csv=[["UTC","Parent","Method","Transaction","MMK","Status"],...rows].map(row=>row.map(v=>'"'+String(v).replace(/^[=+@-]/,"'$&").replaceAll('"','""')+'"').join(",")).join("\r\n");
 const a=document.createElement("a");a.href=URL.createObjectURL(new Blob(["\ufeff",csv],{type:"text/csv"}));
 a.download="ka-gyi-sales.csv";a.click();setTimeout(()=>URL.revokeObjectURL(a.href),500);
};
setTimeout(()=>el("exit").click(),15*60*1000);
