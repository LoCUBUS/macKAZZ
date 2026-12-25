from pathlib import Path
import base64,json
files={str(p):base64.b64encode(p.read_bytes()).decode() for p in [*Path('sheets').rglob('*.png'),Path('toy/yarn.png')]}
Path('KAZZ-Trio-Studio.html').write_text(Path('demo.tpl').read_text().replace('MANIFEST',Path('manifest.json').read_text()).replace('FILES',json.dumps(files)))
