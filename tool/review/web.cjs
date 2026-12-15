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
   const area=await page.locator('iframe').boundingBox();
   if(!area || area.width>940 || area.width<320)throw Error('Chybné rozměry kuchařky');
   const start=await page.frameLocator('iframe').locator('flt-glass-pane,flutter-view').count();
   if(!start)throw Error('Flutter nenaběhl');
   await page.mouse.click(area.x+area.width/2,area.y+area.height*.43);
   await shot('recipe');
   if(w===1440){
    const value='Vytáhnout máslo z lednice';
    await page.locator('#notes').fill(value);
    await page.reload();
    await page.waitForTimeout(5000);
    if(await page.locator('#notes').inputValue()!==value)throw Error('Ztracená poznámka');
    await shot('poznamka');
   }
   if(w===412){await page.goto('http://127.0.0.1:8431/#/home');await page.reload();await page.waitForTimeout(4200);await shot('restart');}
   console.log(w,'page errors',errors.length);
   await page.close();
   if(errors.length)throw Error('Chyba při startu webu');
  }
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
