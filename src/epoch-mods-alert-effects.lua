-- Shared client emotes and sounds for live alerts and tracker entries.
do
local E=EpochModsStormscion
-- Append sounds so existing numeric selections keep their meaning.
local sounds={
 [0]={'None'},
 {'Raid warning',[[Sound\Interface\RaidWarning.wav]]},
 {'Ready check',[[Sound\Interface\ReadyCheck.wav]]},
 {'Bell',[[Sound\Interface\AlarmClockWarning3.wav]]},
 {'Thunder',[[Interface\AddOns\EpochModsStormscion\Media\Trackers\thunder.wav]]},
 {'Heartbeat',[[Interface\AddOns\EpochModsStormscion\Media\Trackers\heartbeat.wav]]},
 {'Tutorial ping',[[Sound\Interface\igTextPopupPing02.wav]]},
 {'Whisper ping',[[Sound\Interface\iTellMessage.wav]]},
 {'Target click',[[Sound\Interface\iSelectTarget.wav]]},
 {'Button tap',[[Sound\Interface\iUIInterfaceButtonA.wav]]},
 {'Map tick',[[Sound\Interface\uMiniMapZoom.wav]]},
 {'Short beep',[[Sound\Interface\VoiceChatOn.wav]]},
 {'Loot pickup',[[Sound\Interface\UiLootPickUpItem.wav]]},
 {'Coin jingle',[[Sound\Interface\LootCoinSmall.wav]]},
 {'Page turn',[[Sound\Interface\iAbilitiesTurnPageA.wav]]},
 {'Book shut',[[Sound\Interface\iAbilitiesCloseA.wav]]},
 {'Metal draw',[[Sound\Interface\UnsheathMetal.wav]]},
 {'Shield clang',[[Sound\Item\Weapons\Mace2HMetal\2hMaceMetalHitMetalShield1a.wav]]},
 {'Wood knock',[[Sound\Effects\DeathImpacts\mDeathImpactSmallWoodA.wav]]},
 {'Electric zap',[[Sound\Doodad\ID_Forge_Zap02.wav]]},
 {'Gem chime',[[Sound\Interface\JewelcraftingFinalize.wav]]},
}
local FX={
 SoundOptions={},SoundPaths={},SoundLabels={},SoundChoices={},SoundKeys={},SoundIDs={},
 -- Tokens verified against the original client's EmotesText and EmotesTextSound tables.
 EmoteLabels={['']='None',ATTACKMYTARGET='Attack my target',CHARGE='Charge',CHEER='Cheer',
  CONGRATULATE='Congratulations',FLEE='Flee',FLIRT='Flirt',FOLLOW='Follow me',
  HEALME='Heal me',HELLO='Hello',HELPME='Help me',INCOMING='Incoming',JOKE='Joke',
  LAUGH='Laugh',NO='No',OOM='Out of mana',OPENFIRE='Open fire',ROAR='Roar',SIGH='Sigh',
  THANK='Thank you',TRAIN='Train',WAIT='Wait',WHISTLE='Whistle',YAWN='Yawn'},
}
for index=0,#sounds do
 local label,path=unpack(sounds[index])
 FX.SoundOptions[index+1],FX.SoundLabels[index],FX.SoundPaths[index]=label,label,path
 FX.SoundChoices[index+1]={value=index,label=label}
 local key=path and 'Storm UI: '..label or ''
 FX.SoundKeys[index],FX.SoundIDs[key]=key,index
end
FX.EmoteOptions={}
for token,label in pairs(FX.EmoteLabels)do
 FX.EmoteOptions[#FX.EmoteOptions+1]={value=token,label=label}
end
table.sort(FX.EmoteOptions,function(a,b)
 if a.value=='' or b.value==''then return a.value==''and b.value~=''end
 return a.label<b.label
end)
function FX.PlaySound(index)
 local path=FX.SoundPaths[tonumber(index)or 0]
 return path and PlaySoundFile and pcall(PlaySoundFile,path)
end
function FX.PlayEmote(token)
 return token~='' and FX.EmoteLabels[token] and DoEmote and pcall(DoEmote,token)
end
E.AlertEffects=FX
end
