-- Run from the engine root with LuaJIT. Exercise the real Gen 1 input,
-- movement and follower code with a walkable map and no ROM data.
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
require("src.core.GameVersion").set("yellow")
local Game = require("src.core.Game")
local Input = require("src.core.Input")
local Player = require("src.world.Player")
local Follower = require("src.world.PikachuFollower")
local NPC = require("src.world.NPC")
local run = T.sdk.loadMod("mods/modern_ui_suite", {data=T.fixtures.fresh(), dev=true})
T.eq(#run.errors, 0, "Yellow loads the suite")
Game.data, Game.mods, Game.input = run.data, run.loader, Input
Game.data.sprites = {SPRITE_RED={image="test-player"}, SPRITE_PIKACHU={image="test-follower"}}
Game.data.field = Game.data.field or {}
Game.save = {
  version="yellow", options={}, flags={EVENT_GOT_STARTER=true}, pikachuInBall=false,
  player={id=1,name="TEST"}, party={{species="PIKACHU",hp=20,otId=1,ot="TEST"}},
}
Game.writeOptions = function() return true end
local player = Player.new(Game.data, 5, 5, "right")
local follower = setmetatable({cellX=4,cellY=5,pikachuFollower=true}, NPC)
local map = {def={tileset="OVERWORLD"}, inBounds=function() return true end,
  isWalkableCell=function() return true end, cellTile=function() return 0 end}
local field = {isOverworld=true,player=player,map=map,npcs={follower},entities={}}
Game.stack = require("src.core.StateStack")
Game.stack:init()
Game.stack:push(field)
Input:init(false)
Game.mods.events:emit("game.ready",{game=Game})
local opts = Game.mods.modOptions.modern_ui_suite

local function bind(overlay)
  Game.save.options.bindings = overlay
  Input:reset()
  Input:applyBindings(overlay)
  Input:step()
end
local function walk(frames, reason)
  T.eq(player:tryMove("right", map, {}), "moved", reason .. " starts a step")
  T.eq(player.stepFramesCur, frames, reason)
  Follower.update(Game, field)
  T.eq(follower.stepFrames, frames, reason .. " sets the same follower cadence")
  for i=1,player.stepFramesCur do
    player:update()
    if i>1 then follower:update(map, {}) end
  end
  T.eq(follower.cellX, player.cellX-1, "Yellow partner finishes one tile behind")
end
local function tap(key)
  Game:keypressed(key)
  Game:keyreleased(key)
  Input:step()
end

Game:keypressed("x")
Input:step()
walk(16, "shoes default off")
opts["qol.running_shoes"]="hold"
walk(8, "default X runs")
Game:keyreleased("x")
Input:step()
walk(16, "release walks")

opts["fullctl.enabled"]=true
-- The binding editor only saves the slot that changed.
bind({b={pad="y"}})
Game:keypressed("x")
Input:step()
walk(8, "pad-only rebind retains keyboard B")
Game:gamepadpressed(nil,"y")
Game:keyreleased("x")
Input:step()
walk(8, "second source keeps B held")
Game:gamepadreleased(nil,"y")
Input:step()
walk(16, "all sources released")
for _,binding in ipairs({{key="k"},"k"}) do
  bind({b=binding})
  Game:gamepadpressed(nil,"b")
  Input:step()
  walk(8, "key-only rebind retains controller B")
  Game:gamepadreleased(nil,"b")
  Input:step()
  T.eq(Input.keyBindings.x, nil, "replaced key stays unbound")
end

opts["qol.running_shoes"]="toggle"
bind({b={pad="y"}})
Game.stack:push({isBattle=true})
tap("x")
Game.stack:pop()
walk(16, "cancelling a menu does not start running")
tap("x")
Input:step()
walk(8, "quick B tap toggles running after release")
Game.save.onBike=true
T.eq(player:stepLength(), player.bikeStepFrames, "cycling remains native")
Game.save.onBike=false
player.surfing=true
T.eq(player:stepLength(), 16, "surfing remains native")
player.surfing=false
player.inputLocked=true
T.eq(player:stepLength(), 16, "scripted steps remain native")
player.inputLocked=false
tap("x")
walk(16, "second tap restores walking")
tap("x")
Game.mods.events:emit("save.loaded",{game=Game,save=Game.save})
walk(16, "loading a save clears the toggle")

-- A polling pass must not resurrect the former pad button.
bind({b={pad="y"},speedUp=false})
T.eq(Input.padActions.rightshoulder,nil,"cleared speed binding stays cleared")
for _,entry in ipairs(Input.padPoll or {}) do
  T.eq(entry.btn, Input.padBindings[entry.button], "poll matches the active binding for "..entry.button)
end
opts["fullctl.analog_left"]=false
opts["fullctl.analog_right"]=true
bind({})
Game:gamepadaxis(nil,"leftx",1)
T.check(not Input:isDown("right"),"disabled left stick stays neutral through Game")
Game:gamepadaxis(nil,"leftx",0)
Game:gamepadaxis(nil,"rightx",1)
T.check(Input:isDown("right"),"right stick moves through Game")
Game:gamepadaxis(nil,"rightx",0)
T.check(not Input:isDown("right"),"stick returns to neutral")
opts["fullctl.enabled"]=false
bind({})
T.eq(Input.keyBindings.backspace,"b","disabling Full Control restores native aliases")
T.finish("Yellow Running Shoes and desktop bindings")
