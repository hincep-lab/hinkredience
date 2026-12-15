const {chromium}=require('playwright-core');
const fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN,headless:true,args:['--enable-unsafe-swiftshader']});
 try{
  for(const [w,h] of [[412,891],[1440,940],[320,680]]){
   const page=await browser.newPage({viewport:{width:w,height:h},locale:'cs-CZ'});
   const errors=[];
   page.on('pageerror',e=>{errors.push(e.message);console.log(String(e).slice(0,250))});
   page.on('console',m=>{if(m.type()==='error')console.log(m.text().slice(0,200))});
   await page.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:8431/')?r.continue():r.abort());
   const shot=async label=>{await page.waitForTimeout(1400);await page.screenshot({path:'build/webtest/'+label+w+'.png'});};
   await page.goto('http://127.0.0.1:8431/');
   await page.waitForTimeout(6200);
   await shot('domu');
   const start=await page.locator('flt-glass-pane,flutter-view').count();
   if(!start)throw Error('Flutter nenaběhl');
   await page.mouse.click(w/2,h*.45);
   await shot('recipe');
   if(w===412){await page.goto('http://127.0.0.1:8431/#/home');await page.reload();await page.waitForTimeout(4200);await shot('restart');}
   console.log(w,'page errors',errors.length);
   await page.close();
   if(errors.length)throw Error('Chyba při startu webu');
  }
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
