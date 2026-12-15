from pathlib import Path
import base64, json, struct, sys
old,new=map(Path,sys.argv[1:3])
def uri(p,mime='image/png'):
 return 'data:'+mime+';base64,'+base64.b64encode(p.read_bytes()).decode('ascii')
base=Path(__file__).parent
html=(base/'report.html').read_text().replace('@mascot',uri(base.parent.parent/'assets/images/portrait-still.webp','image/webp'))
pages=[]
for r in (base/'screens.txt').read_text().splitlines():
 ident,section,title,desc,task=r.split('|')
 fs=[x/(ident+'.png') for x in (old,new)]
 assert all(f.is_file() for f in fs)
 dims=[struct.unpack('>II',f.read_bytes()[16:24]) for f in fs]
 assert dims[0]==dims[1]
 hint={(824,1782):'Rozměry Galaxy S24 Ultra',(750,1624):'Rozměry iPhonu 13 mini',(640,1280):'Malý displej 320 × 640'}[dims[0]]
 pages.append(dict(id=ident,section=section,title=title,desc=desc,task=task,size=hint,pics=[uri(f) for f in fs]))
assert len(set(p['id'] for p in pages))==40
out=Path('HINKredience-Porovnani.html')
out.write_text(html.replace('/*@pages*/[]',json.dumps(pages,ensure_ascii=False,separators=(',',':'))))
print(out,out.stat().st_size,len(pages))

