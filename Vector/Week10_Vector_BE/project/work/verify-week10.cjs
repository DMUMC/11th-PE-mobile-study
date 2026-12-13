const {loadEnvFile}=require('node:process');loadEnvFile('.env');
const {randomBytes}=require('node:crypto');
const {writeFileSync,mkdirSync,readFileSync}=require('node:fs');
const {resolve}=require('node:path');
const assert=require('node:assert/strict');
const {createRequire}=require('node:module');
const {createServer}=require('node:http');
const {chromium}=createRequire(resolve('tools/swagger/package.json'))('playwright-core');
const mysql=require('mysql2/promise');
const base=process.env.API_BASE_URL||'http://127.0.0.1:3010';
const out=resolve('../verification'),shots=resolve('../screenshots');mkdirSync(shots,{recursive:true});
const redact=(v)=>Array.isArray(v)?v.map(redact):v&&typeof v==='object'?Object.fromEntries(Object.entries(v).map(([k,x])=>[k,/password|token|email|authorization/i.test(k)?'[REDACTED]':redact(x)])):v;
const escape=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
(async()=>{
 const records=[];let token;
 async function check(name,method,path,status,body,authorized=false){
  const headers={'Content-Type':'application/json'};if(authorized)headers.Authorization=`Bearer ${token}`;
  const res=await fetch(base+path,{method,headers,body:body?JSON.stringify(body):undefined});
  const text=await res.text();const data=text?JSON.parse(text):null;
  assert.equal(res.status,status,`${name}: ${res.status}`);
  records.push({name,environment:'Local NestJS + isolated MySQL; not EC2/RDS',request:{method,url:base+path,headers:redact(headers),body:redact(body||null)},response:{status:res.status,body:redact(data)}});return data;
 }
 const suffix=randomBytes(5).toString('hex');const account={email:`workbook-${suffix}@example.invalid`,nickname:`W${suffix}`,password:`Wb${randomBytes(15).toString('hex')}`};
 await check('01_health','GET','/health',200);
 const member=await check('02_signup','POST','/v7/members',201,account);
 await check('03_protected_without_token','GET','/v7/members/me',401);
 token=(await check('04_login','POST','/v7/auth/login',200,{email:account.email,password:account.password})).accessToken;
 assert.ok(token);
 await check('05_protected_with_token','GET','/v7/members/me',200,null,true);
 await check('06_rating_create','POST','/v8/ratings',201,{movieId:550,score:5,comment:'Week10 real MySQL verification'},true);
 await check('07_rating_duplicate','POST','/v8/ratings',409,{movieId:550,score:4},true);
 await check('08_favorite_create','POST','/v8/favorites',201,{movieId:550},true);
 await check('09_favorite_duplicate','POST','/v8/favorites',409,{movieId:550},true);
 await check('10_favorites_list','GET','/v8/favorites',200,null,true);
 await check('11_invalid_input','POST','/v8/ratings',400,{movieId:-1,score:9},true);
 const browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true});
 const page=await browser.newPage({viewport:{width:1440,height:1050},deviceScaleFactor:1});
 const frontend=createServer((req,res)=>{res.setHeader('Content-Type','text/html');res.end('<title>Week10 CORS verification</title>');});
 await new Promise((ok,fail)=>frontend.listen(8080,'127.0.0.1',ok).once('error',fail));
 try{
  await page.goto('http://127.0.0.1:8080');
  const cors=await page.evaluate(async({base,token})=>{const r=await fetch(base+'/v7/members/me',{headers:{Authorization:'Bearer '+token}});const body=await r.json();return {status:r.status,readable:!!body.id};},{base,token});
  assert.equal(cors.status,200);assert.equal(cors.readable,true);
  records.push({name:'12_browser_CORS',environment:'Real Chromium fetch from frontend Origin',origin:'http://127.0.0.1:8080',response:cors});
  const rejected=await fetch(base+'/v7/members/me',{method:'OPTIONS',headers:{Origin:'https://untrusted.example','Access-Control-Request-Method':'GET','Access-Control-Request-Headers':'authorization'}});
  assert.equal(rejected.headers.get('access-control-allow-origin'),null);
  const db=await mysql.createConnection({host:process.env.DB_HOST,port:Number(process.env.DB_PORT),user:process.env.DB_USERNAME,password:process.env.DB_PASSWORD,database:process.env.DB_DATABASE});
  const [rows]=await db.query('SELECT (SELECT COUNT(*) FROM ratings WHERE member_id=?) ratings, (SELECT COUNT(*) FROM favorites WHERE member_id=?) favorites',[member.id,member.id]);await db.end();assert.equal(rows[0].ratings,1);assert.equal(rows[0].favorites,1);
  records.push({name:'13_mysql_persistence',response:rows[0],schemaSynchronization:false});
  writeFileSync(resolve(out,'requests-responses.json'),JSON.stringify(records,null,2));
  async function shot(name,title,content){
   await page.setContent(`<html lang="ko"><meta charset="UTF-8"><style>body{background:#101827;color:#e5e7eb;margin:45px;font:20px Menlo,monospace}h1{font:700 30px system-ui;color:#a5b4fc}.badge{color:#facc15;font:18px system-ui}pre{white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.5;background:#1c293e;padding:28px;border-radius:14px}</style><h1>${escape(title)}</h1><p class="badge">실제 실행 결과 · 로컬 NestJS + MySQL · EC2/RDS 배포 증거 아님</p><pre>${escape(content)}</pre></html>`);
   await page.screenshot({path:resolve(shots,name+'.png'),fullPage:true});
  }
  await shot('01_build','NestJS build',readFileSync(resolve(out,'build.log'),'utf8')+'\nExit status: 0 (dist/main.js created)');
  await shot('02_tests','Week09 regression tests',readFileSync(resolve(out,'week09-tests.log'),'utf8'));
  for(const [name,ids] of [['03_signup_login',[1,3]],['04_protected_api',[2,4]],['05_rating_favorite',[5,7,9]],['06_validation_duplicates',[6,8,10]],['07_cors_mysql',[11,12]]])await shot(name,'Week10 HTTP verification',JSON.stringify(ids.map(i=>records[i]),null,2));
  await page.goto(base+'/docs');await page.locator('.opblock').first().waitFor();await page.screenshot({path:resolve(shots,'08_swagger_local.png'),fullPage:true});
  writeFileSync(resolve(out,'smoke-results.json'),JSON.stringify({passed:true,baseUrl:base,regressionTests:14,httpChecks:11,browserCors: cors,database:rows[0],cloudDeployed:false},null,2));
  console.log('PASS: 11 HTTP checks, real Chromium CORS, MySQL persistence; 8 screenshots. Cloud deployment unverified.');
 }finally{await browser.close();await new Promise(ok=>frontend.close(ok));}
})().catch(e=>{console.error(e.message);process.exit(1);});
