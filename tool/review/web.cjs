const {webkit,devices}=require('playwright');
const fs=require('node:fs');
(async()=>{
 const browser=await webkit.launch({headless:true});
 const base='http://127.0.0.1:8431/';
 try{
  for(const [w,h,top,bottom] of [[375,667,0,0],[393,852,59,34],[430,932,59,34]]){
   const context=await browser.newContext({...devices['iPhone 13'],viewport:{width:w,height:h},screen:{width:w,height:h},locale:'cs-CZ',deviceScaleFactor:2});
   const errors=[];
   const open=async()=>{
    const page=await context.newPage();
    page.on('pageerror',e=>{errors.push(e.message);console.log(String(e).slice(0,250))});
    page.on('console',m=>{if(['error','warning'].includes(m.type()))console.log(m.text().slice(0,200))});
    page.on('response',r=>{if(r.status()>=400)console.log('HTTP',r.status(),r.url())});
    await page.route('**/*',r=>r.request().url().startsWith(base)?r.continue():r.abort());
    await page.goto(base);
    await page.addStyleTag({content:':root{--top:'+top+'px;--bottom:'+bottom+'px}'});
    await page.locator('flutter-view').first().waitFor({state:'attached',timeout:30000});
    await page.locator('#loading').waitFor({state:'detached',timeout:30000});
    await page.waitForTimeout(3000);
    const rect=await page.locator('flutter-view').first().boundingBox();
    console.log(w,'WebKit rect',rect);
    if(!rect || rect.y<top || rect.height+rect.y>h-bottom+1 || rect.width!=w)throw Error('Chybné rozměry');
    return page;
   };
   let page=await open();
   const shot=async label=>{await page.waitForTimeout(1300);await page.screenshot({path:'build/webtest/'+label+w+'.png'});};
   await shot('domu');
   await page.touchscreen.tap(Math.round(w/2),top+343);
   await shot('recipe');
   if(w===393){
    const href=page.url();
    console.log('detail',href);
    await page.touchscreen.tap(w-124,top+30);
    await shot('heart');
    await page.close();
    page=await open();
    await shot('restart');
    if(href!==base && href!==page.url()){
     await page.goto(href);
    }else{
     await page.touchscreen.tap(Math.round(w/2),top+343);
    }
    await shot('restored');
   }
   console.log(w,'page errors',errors.length);
   await context.close();
   if(errors.length)throw Error('Chyba při startu webu');
  }
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
