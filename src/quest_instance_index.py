"""Supplement Epoch's spawn index with the location of each individual quest step."""
import re


# Only match directions into an instance. Nearby camps, unlocks and chain neighbours
# are not evidence that an objective is inside. These aliases are Epoch-specific.
LOCATIONS = {
    **{name: (name,) for name in (
        "Gnomeregan", "Scarlet Monastery", "Shadowfang Keep", "Stormwind Stockade",
        "The Deadmines", "Maraudon", "Ragefire Chasm", "Razorfen Downs", "Razorfen Kraul",
        "Wailing Caverns", "Zul'Farrak", "Blackwing Lair", "Molten Core", "Onyxia's Lair",
        "Ruins of Ahn'Qiraj", "Ahn'Qiraj Temple",
    )},
    "Uldaman": ("Uldaman",),
    "Blackrock Depths": ("Blackrock Depths",),
    "Blackrock Spire": ("Blackrock Spire",),
    "Scholomance": ("Scholomance",),
    "Stratholme": ("Stratholme",),
    "Glittermurk Mines": ("Glittermurk Mines",),
    "Blackfathom Deeps": ("Blackfathom Deeps",),
    "Dire Maul": ("Dire Maul",),
    "Sunken Temple": ("Temple of Atal'Hakkar", "Sunken Temple"),
    "Tol Barad": ("Baradin Hold", "Tol Barad"),
    "Zul'Gurub": ("Zul'Gurub",),
}
ALIASES = {alias.lower(): name for name, aliases in LOCATIONS.items() for alias in aliases}
LOCATION = re.compile(
    r"\b(?:in|inside|within|enter|into|from|hall of|denizens of|enclave of|laboratory of|grim guzzler of|"
    r"situation at|travel to) (?:the )?(" + "|".join(map(re.escape, ALIASES)) + r")\b", re.I
)


def epoch_instances(categories, starters, offers, records):
    result = categories.copy()
    for ident in records:
        category, *instances = categories.get(ident, "").split("|")
        if category == "PvP":
            continue
        # Epoch moved Falrin's challenge from Dire Maul to the prison.
        if ident in (8948, 8949, 8950):
            instances = ["Tol Barad"]
        text = offers.get(ident, "").split("Prerequisites:", 1)[0]
        # A failed disguise, an outdoor altar, Stratholme Past and an attunement
        # all mention a place without sending the player into that instance.
        if ident in (6601, 8240, 13149, 26307):
            text = ""
        for match in LOCATION.finditer(text):
            name = ALIASES[match[1].lower()]
            if name in instances:
                continue
            instances.append(name)
        starter = starters.get(ident)
        if starter and starter not in instances:
            instances.append(starter)
        if instances:
            result[ident] = "|".join([category or "Dungeon", *instances])
    return result
