"""Build the standalone, isolated Safari test variant only."""
from pathlib import Path
import json
import sys
web=Path(sys.argv[1])
p=web/'index.html'
s=p.read_text().replace('content="HINKredience°"', 'content="HINK • Test 5"').replace('<title>HINKredience°</title>', '<title>HINKredience° • Náhled 5</title>')
s=s.replace('</style>', '''
    html,body {overflow:hidden; overscroll-behavior:none}
    #cookbook {
      position:absolute;
      top:var(--top,env(safe-area-inset-top,0px));
      bottom:var(--bottom,env(safe-area-inset-bottom,0px));
      left:env(safe-area-inset-left,0px); right:env(safe-area-inset-right,0px);
      overflow:hidden;
    }
    #loading {text-align:center;align-content:center;gap:14px}
    #loading img {width:112px;height:120px;object-fit:contain}
    #loading small {color:#ebd3b6;font-size:14px;font-weight:400}
    #retry {background:#ffad50;border:none;color:#211307;border-radius:20px;padding:12px 25px;font:inherit}
  </style>''')
s=s.replace('<div id="loading">HINKredience° se načítá…</div>', '''<div id="loading" role="status">
    <img alt="" src="assets/assets/images/chef-serve.webp">
    <strong>HINKredience°</strong><small id="phase">Chystám zkušební kuchařku…</small>
    <button id="retry" hidden>Načíst znovu</button>
  </div>
  <div id="cookbook"></div>
  <script>
   const loading=document.querySelector('#loading'),retry=document.querySelector('#retry');
   const slow=setTimeout(()=>{
     document.querySelector('#phase').textContent='Načítání trvá déle. Zkontroluj připojení.';
     retry.hidden=false;loading.style.zIndex=2;
   },35000);
   retry.addEventListener('click',()=>location.reload());
   window.addEventListener('flutter-first-frame',()=>{clearTimeout(slow);loading.remove()},{once:true});
  </script>''')
p.write_text(s)
p=web/'flutter_bootstrap.js'
s=p.read_text()
assert s.count('_flutter.loader.load();')==1
p.write_text(s.replace('_flutter.loader.load();',"""_flutter.loader.load({config:{hostElement:document.getElementById('cookbook')}});"""))
p=web/'manifest.json'
m=json.loads(p.read_text())
m.update(name='HINKredience° • Náhled 5',short_name='HINK • Test 5',id='/nahled-5',start_url='/',scope='/',display='standalone',background_color='#120D09',theme_color='#120D09')
p.write_text(json.dumps(m,ensure_ascii=False,indent=2))
