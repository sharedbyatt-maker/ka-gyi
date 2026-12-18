document.querySelector("form").onsubmit=async event=>{
 event.preventDefault();
 if(!confirm("Request permanent deletion of parent access?"))return;
 const msg=document.querySelector("output");
 try{
 const r=await fetch("/api/delete-request",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({email:document.querySelector("#email").value,reference:document.querySelector("#ref").value})});
 msg.textContent=r.ok?"If the details match, the request is pending owner verification. Confirm through your original contact.":"Check details and try again.";
 }catch{msg.textContent="Connection failed"}
};
