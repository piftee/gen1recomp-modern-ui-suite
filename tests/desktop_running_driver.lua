-- Gen 1 native driver. Use a fresh, silent background test profile.
return function(game)
  local U = dofile(assert(os.getenv("PC_REPO")) .. "/tests/drivers/util.lua")
  local api = assert(game.mods.exports.modern_ui_suite)
  local opts = game.mods.modOptions.modern_ui_suite
  local function find(rows, id)
    for _, row in ipairs(rows) do
      if (row.button or row).id == id then return row end
    end
    error("Missing menu row " .. id)
  end

  U.teleport(game, "PALLET_TOWN", 9, 12, "right")
  U.wait(60)
  local player = game.overworld.player
  opts["fullctl.enabled"] = true
  api.components.full_control.exports.openBindings(game)
  local editor = game.stack:top()
  editor:beginCapture(find(editor.items, "b"))
  game:gamepadpressed(nil, "y")
  game:gamepadreleased(nil, "y")
  editor:commitBindings()
  game.stack:pop()
  assert(game.save.options.bindings.b.pad == "y")
  assert(game.input.keyBindings.x == "b" and game.input.padBindings.y == "b")

  for _,mode in ipairs({"hold", "toggle", "off"}) do
    api.settings.open(game)
    local menu = game.stack:top()
    menu.onChoose(find(menu.items, "unlimited_pp"), menu)
    local page = game.stack:top()
    find(page.rows, "qol.running_shoes").step(game, 1)
    assert(opts["qol.running_shoes"] == mode)
    game.stack:pop()
    game.stack:pop()
    U.wait(2)
    local origin, frames = player.cellX, mode == "off" and 16 or 8
    love.keypressed("x")
    if mode == "toggle" then
      U.wait(1)
      love.keyreleased("x")
      U.wait(1)
    end
    love.keypressed("right")
    U.wait(1)
    assert(player.moving and player.stepFramesCur == frames, mode .. " speed")
    love.keyreleased("right")
    if mode ~= "toggle" then love.keyreleased("x") end
    U.wait(20)
    assert(player.cellX == origin + 1 and player.cellY == 12)
    print("[RUNNING] " .. mode .. " " .. frames .. " frames per tile")
  end

  -- Check the other meaning of RUN using the actual wild battle menu.
  local Battle = require("src.battle.BattleState")
  local Pokemon = require("src.pokemon.Pokemon")
  game.save.party = {Pokemon.new(game.data, "JOLTEON", 50)}
  local battle = Battle.newWild(game, "PIDGEY", 2, {onFinish=function() end})
  game.stack:push(battle)
  battle.introSlide, battle.introBalls, battle.current = 0, nil, nil
  battle.showEnemyTrainer, battle.showPlayerBack = false, false
  battle.enemySendingOut, battle.sendingOut = false, false
  battle.phase, battle.queue, battle.afterQueue = "menu", {}, "menu"
  U.wait(3)
  for _,key in ipairs({"right", "down", "z"}) do
    love.keypressed(key)
    U.wait(1)
    love.keyreleased(key)
    U.wait(1)
  end
  assert(battle.result == "run" and battle.playerRan, "RUN escapes a slow wild opponent")
  print("[RUNNING] PASS desktop controls, Running Shoes and wild battle RUN")
end
