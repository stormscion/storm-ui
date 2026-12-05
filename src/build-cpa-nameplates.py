"""Compile native-data discovery and the coherent visual view into the live file."""
from pathlib import Path
root=Path(__file__).resolve().parent
sources=['cpa-nameplates-core.lua','cpa-nameplates-view.lua']
(root/'cpa-nameplates.lua').write_text('-- GENERATED: edit core/view inputs, then run build-epoch-mods.py.\n'+'\n'.join((root/name).read_text(encoding='utf-8') for name in sources),encoding='utf-8')
print('Built coherent nameplate view; native placement and values retained')
