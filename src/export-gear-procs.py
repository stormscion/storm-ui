"""Export equipped proc IDs from the pinned item templates and Epoch client."""

from importlib import import_module
from pathlib import Path
import sys

from mpyq import MPQArchive

root = Path(__file__).resolve().parent
sql = import_module('build-quest-data').sql
dbc = import_module('export-spell-ranks').read


def export(archive_path):
    archive = MPQArchive(archive_path, listfile=False)
    spell_rows, _ = dbc(archive, 'Spell', 234)
    spells = {row[0]: row for row in spell_rows}
    enchants, _ = dbc(archive, 'SpellItemEnchantment', 38)

    def effects(spell_id):
        spell = spells.get(spell_id)
        if not spell:
            return ()
        return zip(spell[71:74], spell[95:98], spell[116:119])

    def proc_spells(spell_id, chance_on_hit):
        found = set()
        pending = [spell_id] if chance_on_hit else []
        for _, aura, trigger in effects(spell_id):
            if aura in (42, 109, 231) and trigger:
                pending.append(trigger)
            elif aura == 43:  # Proc-trigger damage is attributed to the aura itself.
                pending.append(spell_id)
        while pending:
            current = pending.pop()
            if current not in spells or current in found:
                continue
            found.add(current)
            pending.extend(trigger for effect, aura, trigger in effects(current)
                           if trigger and (effect in (64, 140, 151) or aura in (42, 109, 231)))
        return found

    items = {}
    fields = 'entry InventoryType ' + ' '.join(f'spellid_{i} spelltrigger_{i}' for i in range(1, 6))
    for item, slot, *entries in sql(root / 'quest-data-source', 'item_template', fields):
        if not slot:
            continue
        procs = set()
        for spell_id, trigger in zip(entries[::2], entries[1::2]):
            if spell_id > 0 and trigger in (1, 2):
                procs.update(proc_spells(spell_id, trigger == 2))
        if procs:
            items[item] = procs

    enchant_procs = {}
    for row in enchants:
        procs = set()
        for effect, spell_id in zip(row[2:5], row[11:14]):
            if spell_id and effect in (1, 3):
                procs.update(proc_spells(spell_id, effect == 1))
        if procs:
            enchant_procs[row[0]] = procs

    assert {16400} <= items[4449] and {15494} <= items[11684] and {15601} <= items[11815]
    assert {60065} <= items[40684] and {13897} <= enchant_procs[803]
    lines = ['-- Proc spell IDs from AzerothCore item templates and the installed Epoch client DBCs.',
             'EpochModsStormscion.EquipmentProcSpells={']
    for name, entries in (('items', items), ('enchants', enchant_procs)):
        lines.append(f' {name}={{')
        for entry, spells in sorted(entries.items()):
            lines.append(f'  [{entry}]={{{",".join(map(str, sorted(spells)))}}},')
        lines.append(' },')
    lines.extend(('}', ''))
    (root / 'cpa-aura-gear-proc-data.lua').write_text('\n'.join(lines), encoding='utf-8')
    print(f'Exported proc IDs for {len(items)} items and {len(enchant_procs)} enchants.')


if __name__ == '__main__':
    export(Path(sys.argv[1]))
