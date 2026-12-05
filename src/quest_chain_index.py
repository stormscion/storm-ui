"""Compile player-followable quest routes from packed provider records."""
import itertools
import json
import re
from collections import defaultdict


def compile_routes(quests, next_quests=None, breadcrumbs=None):
    """Return all canonical routes through mandatory and alternative prerequisites."""
    breadcrumbs = breadcrumbs or {}
    gates = {}
    for quest, row in quests.items():
        prior = row[4]
        ids = tuple(dict.fromkeys(map(int, re.findall(r'\d+', prior))))
        if ids and prior[0] in '+&':
            # Keep dangling gates so an incomplete route cannot earn a badge.
            gates[quest] = (prior[0], ids)

    incoming = defaultdict(set)
    for first, second in (next_quests or {}).items():
        if first in quests and second in quests and first != second and first not in breadcrumbs:
            incoming[second].add(first)
    for second, predecessors in incoming.items():
        if len(predecessors) == 1 and not quests[second][4]:
            gates[second] = ('+', tuple(predecessors))

    followed = {first for _, ids in gates.values() for first in ids if first not in breadcrumbs}
    terminals = sorted(set(gates) - followed - set(breadcrumbs))
    memo = {}
    visiting = set()

    def paths(quest):
        if quest in memo:
            return memo[quest]
        if quest in visiting or quest not in quests or len(visiting) >= 100:
            return ()
        if quest in breadcrumbs:
            return ((),)
        visiting.add(quest)
        mode, required = gates.get(quest, ('+', ()))
        choices = [paths(prerequisite) for prerequisite in required]
        if not required:
            combinations = [()]
        elif mode == '&':
            if not all(choices) or product_size(choices) > 96:
                combinations = ()
            else:
                combinations = (tuple(dict.fromkeys(itertools.chain.from_iterable(group)))
                                for group in itertools.product(*choices))
        else:
            combinations = itertools.chain.from_iterable(choices)
        routes = tuple(dict.fromkeys(route + (quest,) for route in itertools.islice(combinations, 96)))
        visiting.remove(quest)
        memo[quest] = routes
        return routes

    def compatible(route):
        members = set(route)
        seen = set()
        race_mask, class_mask = -1, -1
        for quest in route:
            row = quests[quest]
            mode, required = gates.get(quest, ('+', ()))
            mandatory = [ident for ident in required if ident not in breadcrumbs]
            chosen = members.intersection(mandatory)
            if mode == '&' and len(chosen) != len(mandatory):
                return False
            if mode == '+' and (len(chosen) > 1 or (mandatory and not chosen and len(mandatory) == len(required))):
                # Parallel branches sharing a choice must agree on its prerequisite.
                return False
            if chosen - seen:
                return False
            seen.add(quest)
            race_mask &= int(row[2]) or -1
            class_mask &= int(row[3]) or -1
            if members.intersection(map(int, re.findall(r'\d+', row[9]))):
                return False
        return bool(race_mask and class_mask)

    routes = sorted({route for quest in terminals for route in paths(quest) if compatible(route)})
    notable = {quest for route in routes if len(route) >= 4 for quest in route}
    routes = [route for route in routes if any(quest in notable for quest in route)]
    optional = defaultdict(list)
    for first, second in sorted(breadcrumbs.items()):
        if first in quests and second in notable:
            optional[second].append(first)
    return routes, optional


def product_size(choices):
    size = 1
    for group in choices:
        size *= len(group)
    return size


def packaged_quests(out, provider):
    prefix = 'StormUIQuestData' + provider
    for region in ('Eastern', 'Kalimdor', 'Northrend', 'Outland', 'Other'):
        file = out / (prefix + region) / 'Data.lua'
        if file.exists():
            for line in file.read_text(encoding='utf-8').splitlines():
                match = re.fullmatch(r'\[(\d+)\]=(".*"),', line)
                if match:
                    raw = json.loads(match[2])
                    yield int(match[1]), raw.split('\n', 1)[0].split('|')


def write_chain_pack(out, provider, quests, next_quests=None, breadcrumbs=None):
    if not quests:
        raise ValueError(f'No packaged quests found for {provider} in {out}')
    routes, optional = compile_routes(quests, next_quests, breadcrumbs)
    prefix = 'StormUIQuestData' + provider
    name = prefix + 'Chains'
    folder = out / name
    folder.mkdir(parents=True, exist_ok=True)
    (folder / (name + '.toc')).write_text(
        f'## Interface: 30300\n## Title: Storm UI Quest Chains - {provider}\n'
        f'## Version: 1\n## LoadOnDemand: 1\n## Dependencies: {prefix}\nData.lua\n',
        encoding='utf-8',
    )
    ids = {ident for route in routes for ident in route}
    ids.update(ident for group in optional.values() for ident in group)
    quote = lambda value: json.dumps(value, ensure_ascii=False)
    with (folder / 'Data.lua').open('w', encoding='utf-8') as stream:
        stream.write(f'EpochModsStormscion.QuestData.RegisterChains({quote(provider)},{{\n')
        for route in routes:
            stream.write('{' + ','.join(map(str, route)) + '},\n')
        stream.write('},{\n')
        for ident in sorted(ids):
            title, _, races, classes, _, _, skill, rank, _, exclusive, *_ = quests[ident]
            conflicts = ','.join(re.findall(r'\d+', exclusive))
            extra = ',{' + conflicts + '}' if conflicts else ''
            stream.write(f'[{ident}]={{{quote(title)},{races},{classes},{skill},{rank}{extra}}},\n')
        stream.write('},{\n')
        for ident, group in sorted(optional.items()):
            stream.write(f'[{ident}]={{{",".join(map(str, group))}}},\n')
        stream.write('})\n')
    print(f'{provider}: {sum(len(route) >= 4 for route in routes)} notable or major routes, {len(ids)} indexed quests')


def write_chain_details(out, provider, details_for):
    prefix = 'StormUIQuestData' + provider
    index = out / (prefix + 'Chains') / 'Data.lua'
    ids = {int(ident) for ident in re.findall(r'^\[(\d+)\]=\{"', index.read_text(encoding='utf-8'), re.M)}
    details = details_for(ids)
    name = prefix + 'ChainDetails'
    folder = out / name
    folder.mkdir(parents=True, exist_ok=True)
    (folder / (name + '.toc')).write_text(
        f'## Interface: 30300\n## Title: Storm UI Quest Chain Details - {provider}\n'
        f'## Version: 1\n## LoadOnDemand: 1\n## Dependencies: {prefix}\nData.lua\n',
        encoding='utf-8',
    )
    with (folder / 'Data.lua').open('w', encoding='utf-8') as stream:
        stream.write(f'EpochModsStormscion.QuestData.RegisterChainDetails({json.dumps(provider)},{{\n')
        for ident, detail in sorted(details.items()):
            stream.write(f'[{ident}]={detail},\n')
        stream.write('})\n')
    print(f'{provider}: {len(details)} chain step details')
