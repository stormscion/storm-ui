"""CLI runner/checker for the real Lua5.1 runtime shipped by pinned Lupa2.8."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime,LUA_VERSION,LuaError
assert LUA_VERSION==(5,1),LUA_VERSION
check=sys.argv[1:2]==['-p'];args=sys.argv[2:]if check else sys.argv[1:]
if not args:raise SystemExit('Usage: run-lua51.py [-p] script.lua [arguments]')
runtime=LuaRuntime(unpack_returned_tuples=True)
runtime.globals().arg=runtime.table_from({i:value for i,value in enumerate(args)})
runtime.execute("""
local optional={
 StormUIShieldRuntime='Engine.lua',
 StormUIMouseoverData='Data.lua',
 StormUISpellRanks='Data.lua',
 StormUIProfessionData='Data.lua',
 StormUICharacterStats='Runtime.lua',
}
local loaded={}
function LoadAddOn(name)
 if not optional[name] then return nil,'MISSING' end
 if not loaded[name] then
  dofile('staging-companion/'..name..'/'..optional[name])
  loaded[name]=true
 end
 return true
end
""")
try:
    if check:
        runtime.eval('function(path)local f,e=loadfile(path);assert(f,e)end')(str(Path(args[0])))
    else:
        runtime.eval('function(path)return dofile(path)end')(str(Path(args[0])))
except LuaError as error:
    print(error,file=sys.stderr)
    raise SystemExit(1)
