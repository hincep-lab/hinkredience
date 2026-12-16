const {chromium}=require('playwright-core'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
(async()=>{
 const b=await chromium.launch({executablePath:process.env.CHROME_BIN,headless:true,args:['--disable-dev-shm-usage','--no-sandbox']});
 try{
 for(const [w,h] of [[1440,970],[412,891],[320,670],[850,820],[900,768]]){
 const pg=await b.newPage({viewport:{width:w,height:h},locale:'cs-CZ',deviceScaleFactor:w===412?2:1,acceptDownloads:true});
 const err=[];pg.on('pageerror',e=>err.push(e.message));pg.on('console',m=>{if(m.type()==='error')err.push(m.text().slice(0,125))});pg.on('request',req=>{if(/^http/.test(req.url()))err.push('network')});
 await pg.goto('file://'+path.resolve('HINKredience-Porovnani.html'),{waitUntil:'load'});
 await pg.evaluate(async()=>{await document.fonts.ready;await Promise.all([document.getElementById('pic0').decode(),document.getElementById('pic1').decode()])});
 const dim=await pg.evaluate(()=>[document.body.scrollWidth,document.body.scrollHeight,document.getElementById('pic1').clientWidth,document.getElementById('pic1').clientHeight,document.getElementById('where').options.length]);
 console.log(w,dim,err);assert(dim[0]<=w+1);assert.equal(dim[4],40);assert(dim[2]>100);
 if(w===412){
 await pg.locator('#pair').screenshot({path:'HINKredience-Domu.png'});
}
 await pg.screenshot({path:'testdesk'+w+'.jpg',quality:92,fullPage:true});
 if(w===412||w===1440){
 await pg.click('#next');await pg.click('button[data-show="new"]');assert.equal(await pg.locator('#before').isVisible(),false);await pg.click('#after');await pg.click('#orig');
 assert.ok(await pg.locator('#zoom').isVisible());await pg.click('[data-close="zoom"]');await pg.click('#fix');await pg.fill('#notes','Zvětšit srdíčko – příliš malý symbol.');
 await pg.click('#advance');await pg.click('#good');await pg.reload();await pg.click('#overview');
 assert.equal(await pg.locator('#list .entry').count(),40);assert.ok((await pg.locator('#stat').innerText()).includes('38'));
 await pg.click('#export');assert.ok((await pg.inputValue('#plain')).includes('Zvětšit srdíčko'));
 const [dl]=await Promise.all([pg.waitForEvent('download',{timeout:6000}),pg.click('#download')]);
 assert.ok(fs.readFileSync(await dl.path(),'utf8').includes('srdíčko'));
 await pg.click('[data-close="paper"]');await pg.click('[data-close="ledger"]');
 await pg.evaluate(async()=>{
 for(let i=0;i<pages.length;i++){
 go(i);await Promise.all([$('pic0').decode(),$('pic1').decode()]);
 if(document.body.scrollWidth>window.innerWidth+1)throw Error('overflow '+pages[i].title);
 if($('pic0').naturalWidth!==$('pic1').naturalWidth||$('pic0').clientWidth<100) throw Error('size '+pages[i].id);
 }
 });
 console.log('40 pairs decoded, controls, storage, notes export ok');
 }
 assert(!err.length,err.join(' '));await pg.close();
 }
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exit(1)})
