from pathlib import Path
import argparse
import re
import shutil,runpy,json,hashlib,struct

parser=argparse.ArgumentParser(description='Build Storm UI into the local staging directory.')
parser.add_argument('--baseline',action='store_true',help='Build with product defaults and omit the local profile snapshot.')
portable=parser.add_mutually_exclusive_group()
portable.add_argument('--public',action='store_true',help='Build portable baseline runtimes without private compatibility fixtures or external data exports.')
portable.add_argument('--local-data',action='store_true',help='Build portable runtimes with the locally generated packs that are present.')
parser.add_argument('--output-dir',type=Path,help='Stage addon directories under this path.')
parser.add_argument('--owned-shield',action='store_true',help='Use the first-party shield runtime in a full-data development build.')
args=parser.parse_args()
root=Path(__file__).resolve().parent
version=(root/'STORM-UI-VERSION.txt').read_text(encoding='utf-8').strip()
if not re.fullmatch(r'\d+\.\d+\.\d+',version,flags=re.ASCII):
    parser.error('STORM-UI-VERSION.txt must contain a release version such as 6.5.0.')
portable_build=args.public or args.local_data
default_stage='staging-public' if args.public else 'staging-local-data' if args.local_data else 'staging-companion'
stage=(args.output_dir or root/default_stage).resolve()
if portable_build and stage.exists() and any(stage.iterdir()):
    parser.error('Use an empty output directory for the portable build.')
def local_input(relative):
    return not args.public and (not args.local_data or (root/relative).exists())

runpy.run_path(str(root/'build-cpa-nameplates.py'))
runpy.run_path(str(root/'build-cpa-resource.py'))
if not portable_build:
    runpy.run_path(str(root/'prepare-cpa-cooperation.py'))
    runpy.run_path(str(root/'prepare-ltp-cooperation.py'))
build_globals={'STAGE_ROOT':stage}
runpy.run_path(str(root/'build-storm-gear-rack.py'),init_globals=build_globals)
out=stage/'EpochModsStormscion'
out.mkdir(parents=True,exist_ok=True)
runpy.run_path(str(root/'build-cast-glow.py'),init_globals=build_globals)
runpy.run_path(str(root/'build-radial-annulus.py'),init_globals=build_globals)
retired=json.loads((root/'epoch-mods-retired-assets.json').read_text())
framework=(root/'epoch-mods-framework.lua').read_text(encoding='utf-8')
client_adapter=(root/'epoch-mods-client.lua').read_text(encoding='utf-8')
framework,version_fields=re.subn(
    r"(?m)^EpochModsStormscion = \{version='[^']+'\}$",
    lambda _: f"EpochModsStormscion = {{version='{version}'}}\n"
    + ';(function(...)\n' + client_adapter + '\nend)(nil, EpochModsStormscion)',
    framework,
)
if version_fields!=1:
    raise ValueError('Expected one Storm UI version field in epoch-mods-framework.lua.')
framework=framework.replace('-- SETUP_POLICY',(root/'epoch-mods-class-defaults.lua').read_text(encoding='utf-8')+'\n'+(root/'epoch-mods-setup-policy.lua').read_text(encoding='utf-8'))
if not (args.baseline or portable_build):
    preset=root/'epoch-mods-default-profile.lua'
    if preset.exists():
        literal=preset.read_text(encoding='utf-8').strip()
        assert literal.startswith('return ')
        framework=framework.replace('-- BUNDLED_DEFAULT_PROFILE','E.bundledDefaults='+literal[7:])
framework+='\n'+(root/'epoch-mods-notice-policy.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-profiles.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-grid-dispels.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-fonts.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-toolbar.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-ui-search.lua').read_text(encoding='utf-8')
framework+='\n;(function()\n'+(root/'Iosevka.lua').read_text(encoding='utf-8')+'\nend)()\n'
framework+='\n'+(root/'epoch-mods-healing-provider.lua').read_text(encoding='utf-8')
framework+='\n'+(root/'epoch-mods-gridresize.lua').read_text()
framework+='\n'+(root/'epoch-mods-gridreadout.lua').read_text()
framework+='\n'+(root/'epoch-mods-gridpets.lua').read_text()
framework+='\n'+(root/'epoch-mods-gridbuffs.lua').read_text()
if not portable_build:
    framework+='\n'+(root/'epoch-mods-hotkeys-restore.lua').read_text()
framework+='\n'+(root/'epoch-mods-quality-style.lua').read_text()+'\n'+(root/'epoch-mods-equipment-borders.lua').read_text()
framework+='\n'+(root/'epoch-mods-ltp-foundation.lua').read_text(encoding='utf-8')
(out/'Framework.lua').write_text(framework,encoding='utf-8')
def config_source(name):
    source = (root/name).read_text(encoding='utf-8')
    # Large independent editors need their own Lua 5.1 local-variable budget.
    if name in {'epoch-mods-setup-preview.lua', 'epoch-mods-setup-ui.lua', 'epoch-mods-layout-sharing.lua'}:
        return ';(function()\n' + source + '\nend)()'
    return source

(out/'Config.lua').write_text('\n'.join(config_source(name)for name in [
    'epoch-mods-ui-controls.lua','epoch-mods-config.lua','epoch-mods-action-editor.lua','epoch-mods-trinket-editor.lua','epoch-mods-config-focus-samples.lua','epoch-mods-config-focus.lua',
    'epoch-mods-resource-editor.lua','epoch-mods-spell-catalogue.lua','epoch-mods-spell-search.lua',
    'epoch-mods-spell-picker.lua','epoch-mods-spell-effects.lua','epoch-mods-diagnostics.lua','epoch-mods-general-ui.lua',
    'epoch-mods-diagnostics-ui.lua','epoch-mods-session-review.lua','epoch-mods-tracker-ui.lua','epoch-mods-native-layout.lua','epoch-mods-setup-preview.lua',
    'epoch-mods-setup-ui.lua','epoch-mods-config-search.lua','epoch-mods-layout-sharing.lua']
    if name!='epoch-mods-spell-catalogue.lua' or local_input(name)),encoding='utf-8')
(out/'Bags.lua').write_text('\n'.join((root/name).read_text(encoding='utf-8')for name in [
    'epoch-mods-bags.lua','epoch-mods-bag-autosort.lua','epoch-mods-bag-junk.lua','epoch-mods-bag-qol.lua',
    'epoch-mods-vendor-supplies.lua','epoch-mods-bag-runtime.lua','epoch-mods-qol-modules.lua',
    'epoch-mods-world-gameplay.lua','epoch-mods-chat-history-codec.lua','epoch-mods-chat-controls.lua',
    'epoch-mods-minimap-controls.lua','epoch-mods-tooltip-style.lua','epoch-mods-action-labels.lua',
    'epoch-mods-profession-controls.lua','epoch-mods-character-controls.lua','epoch-mods-frame-colors.lua',
    'epoch-mods-combat-movers.lua','epoch-mods-native-healing.lua','epoch-mods-healing-style.lua','epoch-mods-healing-config.lua'
]),encoding='utf-8')
alerts=(root/'epoch-mods-alerts.lua').read_text(encoding='utf-8')
with (out/'Bags.lua').open('a',encoding='utf-8')as stream:
    for name in ['epoch-mods-combat-text-loader.lua','epoch-mods-bag-destroy.lua','epoch-mods-unified-bags.lua','epoch-mods-display-core.lua','epoch-mods-loot-progress.lua','epoch-mods-loot-rolls.lua','epoch-mods-bag-money.lua','epoch-mods-combat-text.lua','epoch-mods-progress-banners.lua','epoch-mods-nearby.lua','epoch-mods-display-config.lua']:
        stream.write('\n;(function()\n'+(root/name).read_text(encoding='utf-8')+'\nend)()\n')
    stream.write('\n'+alerts+'\n')
    for name in ['epoch-mods-control-auras.lua','epoch-mods-alerts-engine-owned.lua','epoch-mods-alerts-ownership.lua','epoch-mods-alerts-outgoing.lua','epoch-mods-alerts-casts.lua','epoch-mods-alerts-runtime.lua','epoch-mods-alerts-config.lua']:
        stream.write('\n;(function()\n'+(root/name).read_text(encoding='utf-8')+'\nend)()\n')
    for name in ['epoch-mods-cooldowns.lua','epoch-mods-cooldowns-runtime.lua','epoch-mods-cooldowns-config.lua']:
        stream.write('\n;(function()\n'+(root/name).read_text(encoding='utf-8')+'\nend)()\n')
    for name in ['epoch-mods-map-coordinates.lua','epoch-mods-map-group-pins.lua','epoch-mods-stock-aura-swipes.lua','epoch-mods-achievement-toasts.lua','epoch-mods-quest-log-filter.lua','epoch-mods-profession-browser.lua','epoch-mods-expanded-health.lua','epoch-mods-unit-combat.lua','epoch-mods-frame-presentation.lua','epoch-mods-unitframe-preview.lua','epoch-mods-setup.lua',
                 'epoch-mods-reagent-catalogue.lua','epoch-mods-reagent-restock.lua','epoch-mods-automation-config.lua',
                 'epoch-mods-consumable-catalogue.lua','epoch-mods-consumable-macros.lua',
                 'epoch-mods-character-stats-loader.lua','epoch-mods-long-macros.lua','epoch-mods-mouseover.lua','epoch-mods-spell-ranks.lua',
                 'epoch-mods-tooltip-ids.lua','epoch-mods-tooltip-vendor.lua','epoch-mods-disenchant.lua',
                 'epoch-mods-experience.lua','epoch-mods-mail.lua','epoch-mods-action-casts.lua','epoch-mods-action-utility.lua','epoch-mods-action-pages.lua','epoch-mods-action-bindings.lua','epoch-mods-action-layout.lua',
                 'epoch-mods-dungeon-loot-loader.lua',
                 'epoch-mods-interface-sections.lua','epoch-mods-gear-advice.lua','epoch-mods-gear-rack.lua',
                 'epoch-mods-gear-rack-character.lua','epoch-mods-repeat-enchant.lua',
                 'epoch-mods-market-prices.lua','epoch-mods-market-journal.lua',
                 'epoch-mods-auction-house.lua','epoch-mods-auction-sell.lua','epoch-mods-market-tools.lua',
                 'epoch-mods-radial-school-data.lua','epoch-mods-spell-school.lua','epoch-mods-radial-rings.lua',
                 'epoch-mods-questing-loader.lua']:
        if name=='epoch-mods-radial-school-data.lua' and not local_input(name):
            continue
        stream.write('\n;(function()\n'+(root/name).read_text(encoding='utf-8')+'\nend)()\n')
shutil.copy2(root/'epoch-mods-minimap.lua',out/'Minimap.lua')
with (out/'Minimap.lua').open('a',encoding='utf-8') as stream:
    for unit in ('core','widgets','sharing','edges','editor','view','interact','runtime'):
        stream.write('\n;(function()\n'+(root/f'epoch-mods-stormbar-{unit}.lua').read_text(encoding='utf-8')+'\nend)()\n')
runpy.run_path(str(root/'build-stormbar-art.py'),init_globals=build_globals)
shutil.copytree(root/'map-group-pin-media',out/'Media/Maps',dirs_exist_ok=True)
(out/'Media').mkdir(exist_ok=True)
if not portable_build:
    shutil.copy2(root/'nameplate-media/NameplateClassification.tga',out/'Media/NameplateClassification.tga')
for source,target in [('cpa-common.lua','CPACommon.lua'),('cpa-playerframe.lua','CPAPlayerFrame.lua'),('cpa-auras.lua','CPAPlayerAuras.lua'),('cpa-nameplates.lua','CPANameplates.lua'),('cpa-resource.lua','CPAResources.lua')]:
    shutil.copy2(root/source,out/target)
with (out/'CPACommon.lua').open('a',encoding='utf-8') as stream:
    for name in ('epoch-mods-alert-effects.lua','epoch-mods-spell-rules.lua','epoch-mods-group-frames-loader.lua',
                 'epoch-mods-combat-meter-loader.lua','epoch-mods-combat-meter-display.lua'):
        stream.write('\n'+(root/name).read_text(encoding='utf-8')+'\n')
groups=out.parent/'StormUIGroupFrames'
groups.mkdir(exist_ok=True)
for source,target in [('view','View.lua'),('runtime','Runtime.lua'),('editor','Editor.lua')]:
    shutil.copy2(root/f'epoch-mods-group-frames-{source}.lua',groups/target)
shutil.copy2(root/'epoch-mods-group-frames.xml',groups/'Templates.xml')
(groups/'StormUIGroupFrames.toc').write_text('''## Interface: 30300
## Title: Storm UI Group Frames
## Version: 1
## LoadOnDemand: 1
## Dependencies: EpochModsStormscion
View.lua
Runtime.lua
Templates.xml
Editor.lua
''',encoding='utf-8')
# Each extension has a local return scope; one optional class cannot abort later modules.
with (out/'CPAPlayerAuras.lua').open('a',encoding='utf-8') as stream:
    for name in ['cpa-aura-grid.lua','cpa-aura-gear-proc-data.lua','cpa-aura-trackers.lua','cpa-aura-tracker-clicks.lua','cpa-aura-tracker-config.lua','cpa-combat-timers.lua','cpa-timer-sharing.lua']:
        if name=='cpa-aura-gear-proc-data.lua' and not local_input(name):
            continue
        stream.write('\n;(function()\n'+(root/name).read_text(encoding='utf-8')+'\nend)()\n')
frame_media=root/'native-frame-media'
frame_manifest='public-manifest.json' if portable_build else 'manifest.json'
for relative,digest in json.loads((frame_media/frame_manifest).read_text(encoding='utf-8'))['files'].items():
    asset=frame_media/relative
    assert hashlib.sha256(asset.read_bytes()).hexdigest()==digest, relative
    target=out/'Media/UnitFrames'/relative
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(asset,target)
runpy.run_path(str(root/'build-storm-bar-art.py'),init_globals={**build_globals,'PORTABLE_BUILD':portable_build})
runpy.run_path(str(root/'build-alert-sounds.py'))['write_cues'](out/'Media/Trackers')
cpa_media=root/'cpa-recovered-source/merged/Media'
(out/'Media/CPA').mkdir(parents=True,exist_ok=True)
for asset in () if portable_build else cpa_media.glob('*.tga'):
    if 'Media/CPA/'+asset.name in retired: continue
    shutil.copy2(asset,out/'Media/CPA'/asset.name)
(out/'Media/ResourceHUD').mkdir(parents=True,exist_ok=True)
for asset in () if portable_build else (root/'cpa-resource-media').glob('*.tga'):
    if 'Media/ResourceHUD/'+asset.name in retired: continue
    shutil.copy2(asset,out/'Media/ResourceHUD'/asset.name)
# Uniform cross-width mask with one transparent pixel at each edge.
meter_mask = struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,64,8,32,0x28)
meter_row = bytes((255,255,255,0)) + bytes((255,255,255,255))*62 + bytes((255,255,255,0))
(out/'Media/ResourceHUD/MeterLine.tga').write_bytes(meter_mask + meter_row*8)
for relative in retired:
    obsolete=(out/relative).resolve()
    assert obsolete.is_relative_to(out.resolve())
    if obsolete.exists(): obsolete.unlink()
# Retire obsolete generated CUF modules; they must never ship again.
for filename in ['PartyCore.lua','PartyNativeConfig.lua','PartyAuras.lua','PartyPrediction.lua']:
    obsolete=(out/filename).resolve()
    assert obsolete.parent==out.resolve()
    if obsolete.exists(): obsolete.unlink()
obsolete_media=(out/'Media/Party').resolve()
assert obsolete_media.is_relative_to(out.resolve()) and obsolete_media.name=='Party'
if obsolete_media.exists(): shutil.rmtree(obsolete_media)
(out/'Fonts').mkdir(exist_ok=True)
for name in ['IosevkaTerm-SemiBold.ttf','IosevkaTerm-TooltipItalic.ttf','LICENSE.md']:
    shutil.copy2(root/'bundled-font'/name,out/'Fonts'/name)
shield_builder='build-storm-shield.py' if portable_build or args.owned_shield else 'build-psv-integration.py'
runpy.run_path(str(root/shield_builder),init_globals=build_globals)
for name,title,source in (
    ('StormUIMouseoverData','Mouseover Spell Data','epoch-mods-mouseover-targets.lua'),
    ('StormUISpellRanks','Future Spell Rank Data','epoch-mods-spell-ranks-data.lua'),
    ('StormUIProfessionData','Profession Recipe Data','epoch-mods-profession-data.lua'),
):
    if not local_input(source):
        continue
    optional=out.parent/name
    optional.mkdir(exist_ok=True)
    shutil.copy2(root/source,optional/'Data.lua')
    (optional/(name+'.toc')).write_text(
        f'## Interface: 30300\n## Title: Storm UI - {title}\n## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nData.lua\n',
        encoding='utf-8',
    )
if local_input('cpa-aura-form-data.lua') and (out.parent/'StormUISpellRanks'/'Data.lua').exists():
    form_data=out.parent/'StormUISpellRanks'/'Data.lua'
    with form_data.open('a',encoding='utf-8') as stream:
        stream.write('\n'+(root/'cpa-aura-form-data.lua').read_text(encoding='utf-8'))
optional=out.parent/'StormUICharacterStats'
optional.mkdir(exist_ok=True)
stats=(root/'epoch-mods-character-stats.lua').read_text(encoding='utf-8')
runtime=stats[:stats.index('local base=I.ApplySettings')]+"driver:SetScript('OnEvent',S.ApplySettings)\n"
(optional/'Runtime.lua').write_text(runtime,encoding='utf-8')
(optional/'StormUICharacterStats.toc').write_text(
    '## Interface: 30300\n## Title: Storm UI - Character Stats Runtime\n## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nRuntime.lua\n',
    encoding='utf-8',
)
optional=out.parent/'StormUIQuesting'
(optional/'Media').mkdir(parents=True,exist_ok=True)
quest_parts=('Data','Model','Chains','Views','Tracking','Runtime')
for part in quest_parts:
    shutil.copy2(root/f'epoch-mods-quest-{part.lower()}.lua',optional/f'{part}.lua')
for art in ('available.tga','cluster_item.tga','cluster_misc.tga','cluster_mob.tga','complete.tga','complete_c.tga','track.tga','turn_in_x.tga','LICENSE.txt'):
    shutil.copy2(root/'quest-pin-art'/art,optional/'Media'/art)
shutil.copytree(root/'quest-pin-art/Tracking',optional/'Media/Tracking',dirs_exist_ok=True)
(optional/'StormUIQuesting.toc').write_text(
    '## Interface: 30300\n## Title: Storm UI - Questing\n## Version: 1\n'
    '## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\n'
    + ''.join(f'{part}.lua\n' for part in quest_parts),encoding='utf-8',
)
if local_input('quest-data-packs'):
    for folder in sorted((root/'quest-data-packs').glob('StormUIQuestDataStandard*')):
        if (folder/(folder.name+'.toc')).is_file():
            shutil.copytree(folder,out.parent/folder.name,dirs_exist_ok=True)
if args.local_data:
    disenchant_data = root/'disenchant-data-local'/'StormUIDisenchantDataWrath'
    if (disenchant_data/'StormUIDisenchantDataWrath.toc').is_file():
        shutil.copytree(disenchant_data, out.parent/disenchant_data.name, dirs_exist_ok=True)
    for folder in sorted((root/'quest-data-local').glob('StormUIQuestDataEpoch*')):
        if (folder/(folder.name+'.toc')).is_file():
            shutil.copytree(folder,out.parent/folder.name,dirs_exist_ok=True)
if local_input('epoch-mods-dungeon-loot-index.lua'):
    loot_map=out.parent/'StormUIDungeonLootMap'
    loot_map.mkdir(exist_ok=True)
    for part in ('Index','Map'):
        shutil.copy2(root/f'epoch-mods-dungeon-loot-{part.lower()}.lua',loot_map/f'{part}.lua')
    (loot_map/'StormUIDungeonLootMap.toc').write_text(
        '## Interface: 30300\n## Title: Storm UI - Dungeon Loot Maps\n## Version: 1\n'
        '## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nIndex.lua\nMap.lua\n',encoding='utf-8',
    )
loot=out.parent/'StormUIDungeonLoot'
loot.mkdir(exist_ok=True)
shutil.copy2(root/'epoch-mods-dungeon-loot-runtime.lua',loot/'Runtime.lua')
(loot/'StormUIDungeonLoot.toc').write_text(
    '## Interface: 30300\n## Title: Storm UI - Dungeon Loot\n## Version: 1\n'
    '## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nRuntime.lua\n',encoding='utf-8',
)
for provider in ('Wrath','Epoch'):
    name='StormUIDungeonLootData'+provider
    if local_input('dungeon-loot-packs/'+name):
        shutil.copytree(root/'dungeon-loot-packs'/name,out.parent/name,dirs_exist_ok=True)
optional=out.parent/'StormUICombatText'
optional.mkdir(exist_ok=True)
(optional/'Import.lua').unlink(missing_ok=True)
modules=('model','render','events','triggers','runtime','editor')
for module in modules:
    shutil.copy2(root/f'epoch-mods-scroll-{module}.lua',optional/f'{module.title()}.lua')
(optional/'StormUICombatText.toc').write_text(
    '## Interface: 30300\n## Title: Storm UI - Combat Text\n## Version: 5.4.0\n'
    '## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\n'
    + '\n'.join(f'{module.title()}.lua' for module in modules) + '\n',encoding='utf-8',
)
meter=out.parent/'StormUICombatMeter'
meter.mkdir(exist_ok=True)
for module in ('Model','View','Runtime'):
    shutil.copy2(root/f'epoch-mods-combat-meter-{module.lower()}.lua',meter/f'{module}.lua')
with (meter/'Runtime.lua').open('a',encoding='utf-8') as stream:
    stream.write('\n'+(root/'epoch-mods-combat-meter-inspect.lua').read_text(encoding='utf-8'))
(meter/'StormUICombatMeter.toc').write_text(
    '## Interface: 30300\n## Title: Storm UI - Combat Meter\n## Version: 1\n'
    '## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\n'
    '## SavedVariablesPerCharacter: StormUICombatMeterHistory\nModel.lua\nView.lua\nRuntime.lua\n',encoding='utf-8',
)
(out/'EpochModsStormscion.toc').write_text(f'''## Interface: 30300
## Title: Storm UI
## Author: Stormscion
## Notes: Modular interface enhancements, resources and profiles. Open settings with /sui.
## Version: {version}
## OptionalDeps: Grid2, LossOfControl, OPie, MoveAnything
## SavedVariables: EpochModsStormscionDB
Framework.lua
CPACommon.lua
CPAPlayerFrame.lua
CPAPlayerAuras.lua
CPANameplates.lua
CPAResources.lua
HorizontalBars.lua
CPAShield.lua
Bags.lua
Config.lua
Minimap.lua
''',encoding='utf-8')
# Normalize legacy hard-coded fallbacks in frozen source adapters as well.
for path in out.glob('*.lua'):
    text=path.read_text(encoding='utf-8')
    for slash in ['\\','\\\\']:
        text=text.replace(slash.join(['Interface','AddOns','Iosevka','IosevkaTerm-SemiBold.ttf']),slash.join(['Interface','AddOns','EpochModsStormscion','Fonts','IosevkaTerm-SemiBold.ttf']))
    if portable_build and path.name=='CPACommon.lua':
        for old,new in (('Minimalist.tga','Smooth.tga'),('BantoBar.tga','SoftFade.tga'),('LiteStep.tga','Gloss.tga')):
            text=text.replace(old,new)
    if (portable_build or args.owned_shield) and path.name=='CPAResources.lua':
        text=text.replace('-- Segment artwork: Matt Underation / Priest Shield Visualizer.',
                          '-- Segment artwork generated for Storm UI.')
    path.write_text(text,encoding='utf-8')
print('Built Storm UI and its optional runtimes')
