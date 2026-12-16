"""Build the standalone, isolated Safari test variant only."""
from pathlib import Path
import json
import sys
web=Path(sys.argv[1])
p=web/'index.html'
s=p.read_text().replace('content="HINKredience°"', 'content="HINK • Test 5"').replace('<title>HINKredience°</title>', '<title>HINKredience° • Náhled 5</title>')
p.write_text(s)
# Bezpečné okraje, klávesnice, načítání a host element jsou už přímo
# ve web/index.html a web/flutter_bootstrap.js (stejně jako v ostré verzi).
p=web/'manifest.json'
m=json.loads(p.read_text())
m.update(name='HINKredience° • Náhled 5',short_name='HINK • Test 5',id='/nahled-5',start_url='/',scope='/',display='standalone',background_color='#120D09',theme_color='#120D09')
p.write_text(json.dumps(m,ensure_ascii=False,indent=2))
