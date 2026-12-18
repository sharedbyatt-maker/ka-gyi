import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,unlinkSync} from 'node:fs';
import {setTimeout as wait} from 'node:timers/promises';
import assert from 'node:assert/strict';
import {totp} from './worker.ts';

const root='http://127.0.0.1:8989';
const config=JSON.parse(readFileSync('.wrangler/smoke/worker-secrets.json','utf8'));
writeFileSync('.dev.vars',Object.entries(config).map(([k,v])=>k+'='+JSON.stringify(v)).join('\n'),{mode:0o600,flag:'wx'});
const child=spawn(process.execPath,['node_modules/wrangler/bin/wrangler.js','dev','--local','--port','8989','--ip','127.0.0.1'],{
 stdio:['ignore','inherit','inherit'],env:{...process.env,WRANGLER_SEND_METRICS:'false'}
});
try{
 for(let i=0;i<45;i++){
   if(child.exitCode!==null)throw Error('Emulator stopped');
   try{if((await fetch(root+'/api/health')).ok)break}catch{}
   await wait(1000);
 }
 const status=await fetch(root+'/api/health');
 assert.equal(status.status,200);
 assert.equal((await status.json()).schema,2);
 assert.match(await (await fetch(root+'/admin')).text(),/id="signin"/);
 async function post(path,token,otp=''){
   return fetch(root+'/api/admin/'+path,{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token,'X-Code':otp},body:'{}'});
 }
 assert.equal((await post('list','no')).status,403);
 const otp=await totp(config.ADMIN_TOTP,Date.now()/1000);
 const login=await post('login',config.ADMIN_KEY,otp);
 assert.equal(login.status,200);
 const {token}=await login.json();
 assert.equal((await post('login',config.ADMIN_KEY,otp)).status,403);
 const list=await post('list',token);
 assert.equal(list.status,200);
 assert.equal((await list.json()).configuration.sales,false);
 assert.equal((await post('sale',token)).status,503);
 assert.equal((await post('logout',token)).status,200);
 assert.equal((await post('list',token)).status,403);
 console.log('Worker runtime smoke test passed');
}finally{child.kill('SIGTERM');unlinkSync('.dev.vars')}
