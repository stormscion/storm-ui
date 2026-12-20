"""Export spellbook entries from Epoch client tables and verified Reborn trainer data."""
from collections import defaultdict
import json
from pathlib import Path
import re
import struct
import sys

from mpyq import MPQArchive

# Skill lines that appear in the player spellbook, keyed by class mask.
CLASS_TABS = {
    1: ('WARRIOR', 4, (26, 256, 257)),
    2: ('PALADIN', 10, (184, 267, 594)),
    4: ('HUNTER', 9, (50, 51, 163)),
    8: ('ROGUE', 8, (38, 39, 253)),
    16: ('PRIEST', 6, (56, 78, 613)),
    64: ('SHAMAN', 11, (373, 374, 375)),
    128: ('MAGE', 3, (6, 8, 237)),
    256: ('WARLOCK', 5, (354, 355, 593)),
    1024: ('DRUID', 7, (134, 573, 574)),
}

# Class quest abilities and other genuine spellbook entries without a spell family.
FAMILY_EXCEPTIONS = {883, 982, 1515, 2641, 1462, 5225, 6991, 19883}
# Obsolete variants and scripted copies that still appear in the client's class skill lines.
NON_SPELLBOOK_NAMES = {
    'Anti-Magic Zone', 'Beacon of Light', 'Berserk', 'Chaos Bolt', 'Clearcasting', 'Deathchill',
    'Deep Freeze', 'Divine Storm', 'Eye for an Eye', 'Focused', 'Frostbite',
    'Greater Blessing of Kings', 'Greater Blessing of Sanctuary', 'Haunt',
    'Heroic Fury', 'Impact', 'Lava Lash', 'Living Bomb', 'Moonkin Aura',
    'Rampage', 'Shadow Dance', 'Shockwave', 'Survival Instincts', 'The Beast Within', 'Unleashed Rage', 'Vigilance',
}
# Spells with more than one client record carrying the same name and rank.
PREFERRED_IDS = {'Crusader Strike': 150078, 'Execute': 5308, 'Hurricane': 16914, 'Reincarnation': 20608}
# The class pages at https://project-epoch.org/classes/<class> identify trainer
# spells and their starting levels. Resolve each to the player spell in the
# installed DBC. Client levels, flags, family and class masks can differ from the
# trainer, and some skill lines include both the cast and its triggered effects.
# Rows contain spell ID, trainer level, required form, race mask and excluded races.
TRAINER_SPELLS = {
    256: [(34428, 10, 0, 0, 0)],  # Fury: Victory Rush
    257: [(3411, 60, 0, 0, 0), (23920, 54, 0, 0, 0), (12678, 20, 0, 0, 0)],  # Intervene, Spell Reflection, Stance Mastery
    267: [(25895, 60, 0, 0, 0), (25898, 60, 0, 0, 0), (25899, 60, 0, 0, 0)],  # Greater Blessings
    50: [(6197, 14, 0, 0, 0), (13161, 30, 0, 0, 0), (34026, 56, 0, 0, 0)],  # Eagle Eye, Aspect of the Beast, Kill Command
    51: [  # Survival: Feign Death and Tracking
        (1494, 1, 0, 0, 0), (5384, 30, 0, 0, 0), (19878, 32, 0, 0, 0), (19879, 50, 0, 0, 0),
        (19880, 26, 0, 0, 0), (19882, 40, 0, 0, 0), (19884, 18, 0, 0, 0), (19885, 24, 0, 0, 0),
    ],
    163: [(1510, 40, 0, 0, 0)],  # Marksmanship: Volley
    6: [(10, 20, 0, 0, 0)],  # Frost: Blizzard
    8: [(30482, 52, 0, 0, 0)],  # Fire: Molten Armor
    237: [  # Arcane: spell utilities, faction-specific portals and Arcane Barrage
        (66, 36, 0, 0, 0), (12051, 20, 0, 0, 0), (30449, 44, 0, 0, 0), (84660, 22, 0, 0, 0),
        (10059, 40, 0, 1101, 0), (11416, 40, 0, 1101, 0), (11417, 40, 0, 690, 0),
        (11418, 40, 0, 690, 0), (11419, 50, 0, 1101, 0), (11420, 50, 0, 690, 0),
    ],
    373: [(556, 30, 0, 0, 0), (6196, 26, 0, 0, 0)],  # Enhancement: Astral Recall, Far Sight
    374: [(526, 16, 0, 0, 0), (25908, 50, 0, 0, 0), (52129, 28, 0, 0, 0)],  # Cure Poison, Tranquil Air Totem, Water Shield
    375: [(66842, 30, 0, 0, 0), (66843, 40, 0, 0, 0), (66844, 50, 0, 0, 0)],  # Elemental: Call of the Elements/Ancestors/Spirits
    354: [  # Demonology: Eye of Kilrogg, Detect Invisibility, Ritual of Summoning, Sense Demons,
            # Unending Breath, Shadow Ward and Soul Pact
        (126, 22, 0, 0, 0), (132, 26, 0, 0, 0), (698, 20, 0, 0, 0), (5500, 24, 0, 0, 0),
        (5697, 16, 0, 0, 0), (6229, 32, 0, 0, 0), (84704, 58, 0, 0, 0),
    ],
    355: [(27243, 60, 0, 0, 0)],  # Affliction: Seed of Corruption
    593: [(5740, 20, 0, 0, 0)],  # Destruction: Rain of Fire
    134: [(1850, 26, 1, 0, 0), (8998, 28, 1, 0, 0)],  # Feral Combat: Dash, Cower
    573: [(50769, 12, 0, 0, 0)],  # Restoration: Revive
    574: [(33786, 46, 0, 0, 0)],  # Balance: Cyclone
}
TRAINER_RANK_CHAINS = (
    ((10, 20), (6141, 28), (8427, 36), (10185, 44), (10186, 52), (10187, 60)),  # Blizzard
    ((1510, 40), (14294, 50), (14295, 58)),  # Volley
    ((5740, 20), (6219, 34), (11677, 46), (11678, 58)),  # Rain of Fire
    ((52129, 28), (52131, 34), (52134, 41), (52136, 48), (52138, 55)),  # Water Shield
    ((84660, 22), (84661, 34), (84662, 46), (84663, 58)),  # Arcane Barrage
)
PASSIVE = 0x40
HIDDEN = 0x180


def read(archive, name, width):
    data = archive.read_file('DBFilesClient\\' + name + '.dbc')
    magic, count, fields, stride, strings = struct.unpack_from('<4s4I', data)
    assert (magic, fields, stride) == (b'WDBC', width, width * 4)
    end = 20 + count * stride
    assert end + strings == len(data)

    def string(offset):
        return data[end+offset:data.index(b'\0', end+offset)].decode('utf-8', 'replace')

    return struct.iter_unpack('<' + str(fields) + 'I', memoryview(data)[20:end]), string


def class_spells(archive, spells, text, abilities):
    icons, icon_path = read(archive, 'SpellIcon', 2)
    icons = {row[0]: icon_path(row[1]) for row in icons}
    skills, skill_text = read(archive, 'SkillLine', 56)
    tabs = {row[0]: (skill_text(row[3]), icons[row[37]]) for row in skills if row[37] in icons}
    talents, _ = read(archive, 'Talent', 23)
    talent_ids = {spell for row in talents for spell in row[4:13] if spell and spell in spells}
    talent_names = {(spells[spell][208], text(spells[spell][136])) for spell in talent_ids}
    talent_grants = {child for spell in talent_ids for effect, child in zip(spells[spell][71:74], spells[spell][116:119])
                     if effect in (36, 57) and child}
    candidates = defaultdict(set)
    for _, skill, spell, race, classes, excluded_races, excluded_classes, _, _, acquire, *_ in abilities:
        if classes not in CLASS_TABS or classes & excluded_classes or skill not in CLASS_TABS[classes][2] or spell not in spells:
            continue
        row = spells[spell]
        name, rank = text(row[136]), text(row[153])
        level, family = row[38], CLASS_TABS[classes][1]
        passive = bool(row[4] & PASSIVE)
        # A visible class passive can have the generic family. Exclude
        # automatic skill-line grants and auxiliary form/stance aura rows.
        class_passive = passive and acquire == 0 and '(Passive' not in name
        if (not name or not 1 <= level <= 60 or level != row[39] or row[4] & HIDDEN
                or passive and not class_passive
                or row[208] != family and spell not in FAMILY_EXCEPTIONS and not (class_passive and row[208] == 0)
                or rank not in ('', 'Rank 1', 'Shapeshift', 'Racial') and not (class_passive and rank == 'Passive')
                or spell in talent_ids or spell in talent_grants or (family, name) in talent_names
                or name in NON_SPELLBOOK_NAMES or 36 in row[71:74]):
            continue
        if name in PREFERRED_IDS and spell != PREFERRED_IDS[name]:
            continue
        # Cat and Bear ability masks in this client. Keep both choices where a spell accepts either form.
        form = {1: 1, 16: 2, 128: 2, 144: 2, 145: 3}.get(row[12], 0) if skill == 134 and not passive else 0
        candidates[classes, skill, name].add((spell, level, form, race, excluded_races))

    by_tab = defaultdict(set)
    for (classes, skill, _), entries in candidates.items():
        if len({entry[0] for entry in entries}) == 1:
            by_tab[classes, skill].update(entries)
    feral = {entry[0]: entry[1:3] for entry in by_tab[1024, 134]}
    assert feral.items() >= {1082: (20, 1), 5221: (22, 1), 6807: (10, 2), 5211: (14, 2),
                             5487: (10, 0), 768: (20, 0), 5229: (12, 2), 20719: (40, 0)}.items()
    assert not {9007, 16979, 33876, 6252, 3025, 5421, 62600, 84730} & feral.keys()
    assert {1860, 2836} <= {entry[0] for entry in by_tab[8, 39]}
    assert {20608} <= {entry[0] for entry in by_tab[64, 374]}

    lines = ['EpochModsStormscion.UnlearnedClassSpells = {']
    for mask, (class_name, _, class_tabs) in CLASS_TABS.items():
        lines.append(f' {class_name} = {{')
        for skill in class_tabs:
            name, icon = tabs[skill]
            trainer_rows = [entry for entry in TRAINER_SPELLS.get(skill, ()) if entry[0] in spells]
            trainer_names = {text(spells[spell][136]) for spell, *_ in trainer_rows}
            entries = {entry for entry in by_tab[mask, skill] if text(spells[entry[0]][136]) not in trainer_names}
            entries.update(trainer_rows)
            lines.append(f'  {{{json.dumps(name)},{json.dumps(icon)},{{')
            lines.extend('   ' + ','.join(map(str, entry)) + ',' for entry in sorted(entries))
            lines.append('  }},')
        lines.append(' },')
    lines.extend(['}', ''])
    return lines


def main(path):
    if path.is_dir():
        for patch in sorted(path.glob('patch-[A-Z].MPQ'), reverse=True):
            archive = MPQArchive(patch, listfile=False)
            if all(archive.get_hash_table_entry('DBFilesClient\\' + name + '.dbc')
                   for name in ('Spell', 'SpellIcon', 'SkillLine', 'SkillLineAbility', 'Talent')):
                path = patch
                break
        else:
            raise ValueError('No Epoch patch contains the spellbook DBC tables')
    else:
        archive = MPQArchive(path, listfile=False)
    spells, text = read(archive, 'Spell', 234)
    skills, _ = read(archive, 'SkillLine', 56)
    class_skills = {row[0] for row in skills if row[1] == 7}
    spells = {row[0]: row for row in spells}
    ranks = {}
    for row in spells.values():
        rank = re.fullmatch(r'Rank (\d+)', text(row[153]))
        level = row[39]
        if rank and 1 <= level <= 60 and row[38] == level:
            ranks[row[0]] = (text(row[136]), int(rank[1]), level)
    abilities, _ = read(archive, 'SkillLineAbility', 14)
    abilities = list(abilities)
    families = defaultdict(lambda: defaultdict(set))
    for _, skill, spell, race, classes, *rest in abilities:
        if skill in class_skills and not race and spell in ranks:
            name, rank, level = ranks[spell]
            families[skill, name, classes][rank].add((spell, level))

    chains = []
    for ranks_by_number in families.values():
        chain = []
        for rank in range(1, max(ranks_by_number) + 1):
            options = ranks_by_number.get(rank, ())
            if len(options) != 1:
                break
            spell, level = next(iter(options))
            if chain and level < chain[-1][1]:
                break
            chain.append((spell, level))
        if len(chain) > 1:
            chains.append(tuple(chain))
    verified_chains = [chain for chain in TRAINER_RANK_CHAINS if all(spell in spells for spell, _ in chain)]
    verified_names = {(text(spells[spell][136]), spells[spell][208]) for chain in verified_chains for spell, _ in chain}
    chains = [chain for chain in chains
              if (text(spells[chain[0][0]][136]), spells[chain[0][0]][208]) not in verified_names]
    chains = sorted(set(chains).union(verified_chains))
    assert any((17, 6) in chain and (592, 12) in chain for chain in chains)
    assert any((139, 8) in chain and (25315, 60) in chain for chain in chains)
    lines = [f'-- Generated from {path.name} spellbook DBCs and verified Reborn trainer spell data.',
             'EpochModsStormscion.FutureRankChains = {']
    lines += [' {' + ','.join(str(value) for pair in chain for value in pair) + '},' for chain in chains]
    lines.extend(['}', ''])
    lines.extend(class_spells(archive, spells, text, abilities))
    Path(__file__).with_name('epoch-mods-spell-ranks-data.lua').write_text('\n'.join(lines), encoding='utf-8')
    print(f'{len(chains)} unambiguous class chains with {sum(map(len, chains))} rank entries')


if __name__ == '__main__':
    main(Path(sys.argv[1]))
