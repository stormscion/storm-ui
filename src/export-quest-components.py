"""Rebuild bag tooltip links using the Epoch Spell.dbc MPQ and packaged quest directory."""
from collections import defaultdict
from importlib import import_module
from pathlib import Path
import re
import sys

from mpyq import MPQArchive


def export(archive):
    root = Path(__file__).resolve().parent
    directory = (root / 'quest-data-local/StormUIQuestDataEpoch/Directory.lua').read_text(encoding='utf8')
    starters = {int(item) for item in re.findall(r'^\[(\d+)\]="\d+\|', directory.split('},{')[2], re.M)}
    rows, _ = import_module('export-spell-ranks').read(MPQArchive(archive, listfile=False), 'Spell', 234)
    # Only index unambiguous assembly ingredients. General crafting materials
    # used in other recipes should not advertise an unrelated quest.
    products = defaultdict(set)
    for row in rows:
        for effect, product in zip(row[71:74], row[107:110]):
            if effect in (24, 59, 157) and product:
                for item, count in zip(row[52:60], row[60:68]):
                    if item and count and item != product:
                        products[item].add(product)
    grouped = defaultdict(list)
    for item, outputs in sorted(products.items()):
        if len(outputs) == 1 and outputs <= starters:
            grouped[next(iter(outputs))].append(item)
    if 9252 not in grouped[9254]:
        raise ValueError('Missing map assembly data. Check the client archive and quest directory.')
    block = ''.join(' ' + ''.join(f'[{item}]={product},' for item in items) + '\n'
                    for product, items in sorted(grouped.items()))
    source = root / 'epoch-mods-quest-data.lua'
    text = source.read_text(encoding='utf8')
    start = text.index('local assembledItems={\n') + len('local assembledItems={\n')
    end = text.index('}\nfunction D.ComponentStarter', start)
    source.write_text(text[:start] + block + text[end:], encoding='utf8', newline='\n')
    print(f'{sum(map(len, grouped.values()))} components for {len(grouped)} quest starters')


if __name__ == '__main__':
    export(Path(sys.argv[1]))
