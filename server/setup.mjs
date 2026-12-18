import {generateKeyPairSync,randomBytes} from 'node:crypto';
import {existsSync,mkdirSync,readFileSync,writeFileSync} from 'node:fs';
import {homedir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
import {setTimeout as wait} from 'node:timers/promises';

process.chdir(fileURLToPath(new URL('.',import.meta.url)));
process.umask(0o077);
const local=process.argv.includes('--test-local');
const home=local?join(process.cwd(),'.wrangler','smoke'):join(homedir(),'.ka-gyi-cloudflare');
const file=name=>join(home,name);
const write=(name,value)=>writeFileSync(file(name),value,{mode:0o600});
const read=name=>readFileSync(file(name),'utf8');
const statePath='resource.json';
const cfg='wrangler.private.toml';
const pinned='4.176.0';
const cli=join(process.cwd(),'node_modules','wrangler','bin','wrangler.js');
function exec(args,quiet=false,interactive=false){
 const result=spawnSync(process.execPath,[cli,...args],{
   env:{...process.env,WRANGLER_SEND_METRICS:'false',NO_COLOR:'1'},
   encoding:'utf8',stdio:[interactive?'inherit':'ignore',quiet?'pipe':'inherit','inherit']
 });
 if(result.status!==0)throw Error('Wrangler '+args[0]+' failed. Check the Cloudflare message and retry.');
 return result.stdout||'';
}
function secrets(){
 const {privateKey,publicKey}=generateKeyPairSync('rsa',{modulusLength:3072});
 const alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
 const credentials={
   ADMIN_KEY:randomBytes(32).toString('hex'),
   ADMIN_TOTP:[...randomBytes(32)].map(n=>alphabet[n&31]).join(''),
   OTP_SECRET:randomBytes(32).toString('hex'),
   SIGNING_KEY:privateKey.export({format:'pem',type:'pkcs8'})
 };
 write('worker-secrets.json',JSON.stringify(credentials,null,2));
 write('public-key.txt',publicKey.export({format:'der',type:'spki'}).toString('base64'));
 write('admin-private.txt','Admin key: '+credentials.ADMIN_KEY+'\nAuthenticator setup key (time based): '+credentials.ADMIN_TOTP+'\nKeep private. Transfer the key and authenticator secret into separate secure stores. Never send them in chat.\n');
}
function initialize(){
 mkdirSync(home,{recursive:true,mode:0o700});
 if(!existsSync(file(statePath))){
   if(existsSync(file('worker-secrets.json')))throw Error('Resource record missing. Recover it from backup before continuing.');
   const name='kagyi-'+randomBytes(6).toString('hex');
   secrets();
   write(statePath,JSON.stringify({name}));
 }
 const state=JSON.parse(read(statePath));
 if(!/^kagyi-[0-9a-f]{12}$/.test(state.name))throw Error('Invalid resource name');
 for(const key of ['worker-secrets.json','admin-private.txt','public-key.txt'])if(!existsSync(file(key)))throw Error('Recover the missing backup file '+key);
 return state;
}
async function health(url){
 for(let i=0;i<12;i++){
   try{
     const ping=await fetch(url+'/api/health',{signal:AbortSignal.timeout(6000),redirect:'error'});
     const info=await ping.json();
     if(ping.ok && info.service==='ka-gyi' && info.schema===4 && info.ok){
       const page=await fetch(url+'/admin',{signal:AbortSignal.timeout(6000),redirect:'error'});
       if(page.ok && (await page.text()).includes('id="signin"'))return;
     }
   }catch{}
   await wait(2500);
 }
 throw Error('Could not confirm the Worker, D1 and admin page. Do not accept orders.');
}
async function main(){
 if(Number(process.versions.node.split('.')[0])<22)throw Error('Install Node.js 24 LTS.');
 if(!existsSync(cli)){
   const r=spawnSync('npm',['install','--no-save','--no-package-lock','--no-audit','--no-fund','wrangler@'+pinned],
    {shell:process.platform==='win32',stdio:'inherit'});
   if(r.status!==0)throw Error('Install Node.js 24 LTS and retry.');
 }
 if(JSON.parse(readFileSync('node_modules/wrangler/package.json','utf8')).version!==pinned)throw Error('Use a clean setup folder.');
 const state=initialize();
 if(local){
   exec(['d1','migrations','apply','DB','--local']);
   exec(['deploy','--dry-run','--outdir','.wrangler/check','--secrets-file',file('worker-secrets.json')]);
   return;
 }
 if(!process.env.CLOUDFLARE_API_TOKEN)exec(['login'],false,true);
 exec(['whoami']);
 const list=()=>JSON.parse(exec(['d1','list','--json'],true)).find(row=>row.name===state.name);
 let db=list();
 if(!db){
   if(state.id)throw Error('Original database missing. Confirm the account before retrying.');
   exec(['d1','create',state.name],false,false);
   db=list();
 }
 if(!db || !/^[a-f0-9-]{36}$/i.test(db.uuid) || (state.id && state.id!==db.uuid))throw Error('Could not confirm the exact D1 UUID. No migrations applied.');
 state.id=db.uuid;
 write(statePath,JSON.stringify(state));
 const template=readFileSync('wrangler.toml','utf8').replace('kagyi-premium',state.name).replace('kagyi-staging',state.name).replace('00000000-0000-0000-0000-000000000000',db.uuid);
 writeFileSync(cfg,template);
 exec(['d1','migrations','apply','DB','--remote','--config',cfg]);
 const args=['deploy','--config',cfg,'--keep-vars','--secrets-file',file('worker-secrets.json')];
 const result=exec(args,true);
 const url=result.match(/https:\/\/[a-z0-9-]+\.[a-z0-9-]+\.workers\.dev/ig)?.find(u=>u.startsWith('https://'+state.name+'.'))||state.url;
 if(!url || !url.startsWith('https://'+state.name+'.'))throw Error('Confirm your workers.dev subdomain in Cloudflare, then retry.');
 state.url=url;write(statePath,JSON.stringify(state));
 await health(url);
 write('app-config.json',JSON.stringify({KAGYI_API:url,KAGYI_PUBLIC_KEY:read('public-key.txt')},null,2));
 console.log('Verified D1 and admin dashboard. No payment tests were made.');
 console.log('Admin: '+url+'/admin\nStatus: '+url+'/api/health\nPrivate setup files: '+home);
 console.log('Keep this folder private and backed up. Do not share it. New deployments start with sales paused.');
}
main().catch(e=>{console.error(e.message);process.exitCode=1});
