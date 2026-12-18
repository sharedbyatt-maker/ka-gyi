// Production command for Cloudflare Workers Builds. Credentials stay in Cloudflare.
import {execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,unlinkSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
process.chdir(fileURLToPath(new URL('.',import.meta.url)));
const check=process.argv.includes('--check');
const worker='kagyi-premium', database='kagyi-premium-d1';
const config='wrangler.build.toml';
const cli='node_modules/wrangler/bin/wrangler.js';
function run(args,capture=false){
  return execFileSync(process.execPath,[cli,...args],{
    encoding:'utf8',stdio:['ignore',capture?'pipe':'inherit','inherit']
  });
}
function lookup(){
  const rows=JSON.parse(run(['d1','list','--json'],true));
  return rows.find(row=>row.name===database)?.uuid;
}
if(!check && process.env.WORKERS_CI_BRANCH!=='main'){
  throw Error('Deploy only from main in Workers Builds.');
}
let id='11111111-2222-4333-8444-555555555555';
if(!check){
  console.log('Checking Ka Gyi D1. The Workers Builds token needs Account > D1 > Edit.');
  id=lookup();
  if(!id){
    run(['d1','create',database,'--update-config=false']);
    for(let i=0;i<6 && !id;i++){await wait(1500);id=lookup()}
  }
}
if(!/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(id))throw Error('D1 UUID missing');
const base=readFileSync('wrangler.toml','utf8');
const toml=base.replace('kagyi-staging',database).replace('00000000-0000-0000-0000-000000000000',id);
if(!toml.includes('name = "'+worker+'"') || !toml.includes(id) || !toml.includes('database_name = "'+database+'"'))throw Error('Unexpected configuration');
writeFileSync(config,toml,{flag:'wx'});
try{
  const cfg=['--config',config];
  if(check){
    if(!run(['d1','create','--help'],true).includes('update-config'))throw Error('Unsupported Wrangler D1 flags');
    run(['deploy','--dry-run','--keep-vars',...cfg]);
  }else{
    run(['d1','migrations','apply','DB','--remote',...cfg]);
    run(['deploy','--keep-vars',...cfg]);
  }
}finally{unlinkSync(config)}
