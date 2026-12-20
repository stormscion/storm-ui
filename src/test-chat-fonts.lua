assert(_VERSION=='Lua 5.1')
local src=arg[0]:match('^(.*[/\\])') or ''
local bundled=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local friz=[[Fonts\FRIZQT__.TTF]]
local arial=[[Fonts\ARIALN.TTF]]

local function font(path,size,flags)
    local object={path=path,size=size,flags=flags}
    function object:GetFont() return self.path,self.size,self.flags end
    function object:SetFont(face,height,style)
        self.path,self.size,self.flags=face,height,style
    end
    function object:GetRegions() error('font updates must not walk regions') end
    return object
end

local function expectFont(object,path,size,flags,message)
    local actualPath,actualSize,actualFlags=object:GetFont()
    assert(actualPath==path,message..' face: '..tostring(actualPath))
    assert(actualSize==size,message..' size: '..tostring(actualSize))
    assert(actualFlags==flags,message..' flags: '..tostring(actualFlags))
end

local function setup(reload)
    local events,scripts={},{}
    local env=setmetatable({EpochModsStormscion={},EpochModsStormscionDB={}},{__index=_G})
    env._G=env
    function env.IsLoggedIn() return reload end
    function env.CreateFrame()
        return {
            RegisterEvent=function(_,event) events[event]=true end,
            SetScript=function(_,script,fn) scripts[script]=fn end,
        }
    end
    function env.hooksecurefunc(name,callback)
        local original=assert(env[name])
        env[name]=function(...)
            local result=original(...)
            callback(...)
            return result
        end
    end
    function env.EnumerateFrames() error('font updates must not enumerate frames') end
    local function emit(event,...)
        if events[event] then scripts.OnEvent(nil,event,...) end
    end

    env.ChatFrame1=font(arial,14,'OUTLINE')
    env.ChatFrame1.editBox=font(arial,12,'')
    env.ChatFrame1.editBox.header=font(arial,12,'')
    env.ChatFrame2=font(arial,18,'')
    env.ChatFontNormal=font(arial,14,'')
    env.ChatFontSmall=font(arial,10,'')
    env.DEFAULT_CHAT_FRAME=env.ChatFrame1
    env.CHAT_FRAMES={'ChatFrame1','ChatFrame2'}
    env.GMChatFrame=font(arial,14,'OUTLINE')
    env.GameFontNormal=font(friz,12,'')
    function env.ChatFrame_ConfigEventHandler(chatFrame,event)
        if event=='UPDATE_CHAT_WINDOWS' and chatFrame.savedSize>0 then
            local path,_,flags=chatFrame:GetFont()
            chatFrame:SetFont(path,chatFrame.savedSize,flags)
        end
        return true
    end
    function env.FCF_GetCurrentChatFrame() return env.ChatFrame1 end
    function env.FCF_SetChatWindowFontSize(menu,chatFrame,size)
        chatFrame=chatFrame or env.FCF_GetCurrentChatFrame()
        size=size or menu.value
        local path,_,flags=chatFrame:GetFont()
        chatFrame:SetFont(path,size,flags)
        if chatFrame==env.DEFAULT_CHAT_FRAME then env.GMChatFrame:SetFont(path,size,flags) end
        chatFrame.savedSize=size
    end
    function env.FCF_OpenNewWindow()
        env.ChatFrame2.path=arial
        return env.ChatFrame2
    end
    function env.FCF_OpenTemporaryWindow()
        local chatFrame=env.ChatFrame11
        if not chatFrame then
            chatFrame=font(arial,14,'OUTLINE')
            chatFrame.editBox=font(arial,12,'')
            env.ChatFrame11=chatFrame
            table.insert(env.CHAT_FRAMES,'ChatFrame11')
        end
        env.FCF_SetChatWindowFontSize(nil,chatFrame,env.ChatFrame1.savedSize)
        return chatFrame
    end

    setfenv(assert(loadfile(src..'epoch-mods-fonts.lua')),env)()
    setfenv(assert(loadfile(src..'Iosevka.lua')),env)()
    return env,emit
end

local env,emit=setup(false)
local chat=env.ChatFrame1
local db={uiFont='semibold'}
env.EpochModsStormscionDB=db
emit('ADDON_LOADED','EpochModsStormscion')
expectFont(chat,bundled,14,'OUTLINE','saved chat at addon load')
expectFont(env.ChatFontNormal,bundled,14,'','normal chat template')
expectFont(env.ChatFontSmall,bundled,10,'','small chat template')
expectFont(env.GameFontNormal,friz,12,'','unrelated font before login')

emit('PLAYER_LOGIN')
expectFont(env.GameFontNormal,bundled,12,'','existing global font pass')
for _,name in ipairs({'STANDARD_TEXT_FONT','UNIT_NAME_FONT','DAMAGE_TEXT_FONT','NAMEPLATE_FONT'}) do
    assert(env[name]==bundled,name)
end

chat.path=arial
chat.editBox.path=arial
chat.editBox.header.path=arial
env.GameFontNormal.path=friz
emit('PLAYER_ENTERING_WORLD')
expectFont(chat,bundled,14,'OUTLINE','chat at world entry')
expectFont(chat.editBox,bundled,12,'','chat input')
expectFont(chat.editBox.header,bundled,12,'','chat input header')
expectFont(env.GameFontNormal,friz,12,'','no global sweep on world entry')

chat.path,chat.savedSize=arial,18
assert(env.ChatFrame_ConfigEventHandler(chat,'UPDATE_CHAT_WINDOWS')==true)
expectFont(chat,bundled,18,'OUTLINE','saved chat window size')
chat.path,chat.savedSize=arial,0
env.ChatFrame_ConfigEventHandler(chat,'UPDATE_CHAT_WINDOWS')
expectFont(chat,bundled,18,'OUTLINE','default chat cache size')

chat.path=arial
env.FCF_SetChatWindowFontSize({value=16})
expectFont(chat,bundled,16,'OUTLINE','chat menu size')
expectFont(env.GMChatFrame,bundled,16,'OUTLINE','GM chat mirrors main chat')
assert(chat.savedSize==16,'native size persistence')

local other=env.FCF_OpenNewWindow()
expectFont(other,bundled,18,'','opened chat tab')
local temp=env.FCF_OpenTemporaryWindow()
expectFont(temp,bundled,16,'OUTLINE','temporary chat copy')
expectFont(temp.editBox,bundled,12,'','temporary chat input')
temp.path,temp.editBox.path=arial,arial
assert(env.FCF_OpenTemporaryWindow()==temp,'temporary tab reuse')
expectFont(temp,bundled,16,'OUTLINE','reused temporary chat')
expectFont(temp.editBox,bundled,12,'','reused temporary chat input')
emit('ADDON_LOADED','Blizzard_GMChatUI')
expectFont(env.GameFontNormal,bundled,12,'','existing global pass for late addons')
assert(db.uiFont=='semibold' and db.pendingUIFont==nil,'saved Iosevka choice')

local reloaded,reloadEvent=setup(true)
local pending={uiFont='arial',pendingUIFont='friz'}
reloaded.EpochModsStormscionDB=pending
reloadEvent('ADDON_LOADED','EpochModsStormscion')
reloadEvent('PLAYER_LOGIN')
reloadEvent('PLAYER_ENTERING_WORLD')
assert(pending.uiFont=='arial' and pending.pendingUIFont=='friz','reload keeps active and pending choices')
reloaded.ChatFrame1.path=friz
reloaded.FCF_SetChatWindowFontSize({value=20})
expectFont(reloaded.ChatFrame1,arial,20,'OUTLINE','active Arial survives chat updates')

local fresh,freshEvent=setup(false)
fresh.EpochModsStormscionDB=pending
freshEvent('ADDON_LOADED','EpochModsStormscion')
freshEvent('PLAYER_LOGIN')
assert(pending.uiFont=='friz' and pending.pendingUIFont==nil,'fresh login accepts pending choice')
expectFont(fresh.ChatFrame1,friz,14,'OUTLINE','fresh login applies Friz')

local sets,measures=0,0
fresh.UIParent={CreateFontString=function()
    local measure=font()
    measure.Hide=function() end
    measure.SetFont=function(self,path,size,flags)
        sets=sets+1
        if path=='Missing.ttf' then return false end
        self.path,self.size,self.flags=path,size,flags
        return true
    end
    measure.SetText=function(self,text) self.text=text end
    function measure:GetStringWidth()
        measures=measures+1
        local text=self.text:gsub('||', '\1'):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
        text=text:gsub('|T.-|t','@'):gsub('|H.-|h(.-)|h','%1'):gsub('[\128-\191]','')
        return #text*self.size/2
    end
    return measure
end}
local fit=fresh.EpochModsStormscion.FitUnitName
local label=font(friz,12,'OUTLINE')
assert(fit(label,'Épée',6)=='É')
assert(fit(label,'A||Z',12)=='A||')
assert(fit(label,'|TIcon:12|tABC',12)=='|TIcon:12|tA')
assert(fit(label,'A|Hitem:1|hBlade|hZ',18)=='A')
assert(fit(label,'A|Hitem:1|hBlade|hZ',36)=='A|Hitem:1|hBlade|h')
assert(fit(label,'A|Hitem:1|hB||hD|hZ',30)=='A|Hitem:1|hB||hD|h')
local nested='|cffff0000A|cff00ff00BÉ|rCD|r'
assert(fit(label,nested,12)=='|cffff0000A|cff00ff00B|r|r')
local before=measures
assert(fit(label,nested,12)=='|cffff0000A|cff00ff00B|r|r')
assert(measures==before and sets==1,'steady labels reuse their measured text and font')
label.size=14
assert(fit(label,'Épée',6)=='' and sets==2,'size changes invalidate the name fit')
label.path='Missing.ttf'
assert(fit(label,'Épée',6)=='Épée','measurement failure leaves the label intact')

print('Chat font lifecycle, sizes, and saved choices passed (Lua 5.1).')
