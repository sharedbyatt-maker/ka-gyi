document.querySelector("form").onsubmit=async event=>{
 event.preventDefault();
 const remove=event.submitter?.id==="delete";
 if(remove&&!confirm("Permanently delete account and parent access?"))return;
 const msg=document.querySelector("output");
 try{
 const r=await fetch(remove?"/api/erase":"/api/otp",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({email:document.querySelector("#email").value,code:document.querySelector("#code").value,erase:true})});
 msg.textContent=r.ok?(remove?"Account deleted":"If registered, check your inbox within 10 minutes."):"Check details and try again.";
 }catch{msg.textContent="Connection failed"}
};
