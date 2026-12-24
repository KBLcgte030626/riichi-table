-- Riichi Table - UI interaction flow test: plays a full local-practice tonpuusen through the mocked UI.
-- The UI code is the real addon code; only the WoW frame API and the network layer are simulated.
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, AI = UI.App, UI.Session, UI.AI
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end

UI.time = 5000
local FlowSeed = tonumber(arg and arg[1]) or 424242
local chat = {}
local env = {
  myId = "FlowPlayer",
  clock = function() return UI.time end,
  getGroupIds = function() return { "FlowPlayer" } end,
  inGroup = function() return false end,
  notify = function(kind, text) chat[#chat + 1] = tostring(kind) end,
  onChange = function(ses) App:OnSessionChanged(ses) end,
  newRoomId = function() return "RFLOW" end,
  newSeed = function() return FlowSeed end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
ses.defaultSettings.length = "tonpuusen"
ses.defaultSettings.aka = true
ses.defaultSettings.kuitan = true
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show()
App.helpShown = false
App:Refresh()
check(App.lobby.view:IsShown(), "welcome lobby view shown before practice")
check(App.table.view:IsShown() == false, "table hidden before practice")

local function clickBtn(btn, label)
  if not btn then error("button missing" .. (label and (": " .. label) or "")) end
  local sc = btn.scripts and btn.scripts.OnClick
  if not sc then error("button has no OnClick") end
  sc(btn, "LeftButton")
end
local function actionButton(predicate)
  for _, btn in ipairs(App.table.actionButtons) do
    if btn:IsShown() and predicate(btn) then return btn end
  end
  return nil
end
local function byLabel(text)
  return actionButton(function(btn) return btn.label:GetText() == text end)
end
local function claimButton(predicate)
  for _, btn in ipairs(App.table.claimButtons or {}) do
    if btn:IsShown() and predicate(btn) then return btn end
  end
  return nil
end
local function claimByAction(want)
  return claimButton(function(btn)
    local a = btn.claimSpec and btn.claimSpec.action
    if not a or a.type ~= want.type then return false end
    if want.type == "chi" then return a.seq == want.seq end
    return true
  end)
end
local function tileItem(predicate)
  for _, item in ipairs(App.table.pool.items) do
    local f = item.frame
    if f:IsShown() and f.data and predicate(f.data) then return item end
  end
  return nil
end
local function clickTile(item, why)
  if not item then error("tile not found: " .. tostring(why)) end
  local sc = item.frame.scripts and item.frame.scripts.OnClick
  if not sc then error("tile has no OnClick") end
  sc(item.frame, "LeftButton")
end

-- use the real "单机练习" button in the welcome screen
clickBtn(App.lobby.practiceBtn, "practice")
check(ses.room ~= nil and ses.room.localPractice == true, "practice room created by button")
check(ses.game ~= nil and ses.room.status == "playing", "practice game started")
check(App.table.view:IsShown(), "table view shown after starting practice")
check(App.result.frame:IsShown() == false, "result hidden at start")
check(App.lobby.view:IsShown() == false, "lobby hidden while playing")

local stats = { ticks = 0, tileClicks = 0, actionClicks = 0, advanceClicks = 0, riichiModes = 0, hands = 0, claims = 0, wins = 0, draws = 0, handEnds = 0 }
local lastPhase = nil
local ok, err = pcall(function()
  for iter = 1, 12000 do
    local st = ses.game and ses.game.state
    if not st then error("game disappeared") end
    if st.phase == "gameEnd" then break end
    if st.phase ~= lastPhase then
      if st.phase == "handEnd" then stats.handEnds = stats.handEnds + 1 end
      lastPhase = st.phase
    end
    if st.phase == "handEnd" then
      stats.hands = stats.hands + 1
      if ses.game.state.handResult then
        if ses.game.state.handResult.type == "win" then stats.wins = stats.wins + 1 else stats.draws = stats.draws + 1 end
      end
      check(App.result.frame:IsShown(), "result overlay shown at handEnd #" .. stats.handEnds)
      check(App.table.view:IsShown(), "table still under result at handEnd")
      if App.result.btnPrimary:IsShown() then
        clickBtn(App.result.btnPrimary, "next hand")
        stats.advanceClicks = stats.advanceClicks + 1
      else
        ses:RequestAdvance()
      end
    else
      local act = AI.chooseAction(ses.game, 1)
      if act then
        if st.phase == "discard" and st.turnSeat == 1 then
          if act.type == "tsumo" then
            clickBtn(byLabel("自摸"), "tsumo"); stats.actionClicks = stats.actionClicks + 1
          elseif act.type == "riichi" then
            check(not App.table.riichiMode, "riichi mode off before declaration")
            clickBtn(byLabel("立直"), "riichi toggle"); stats.actionClicks = stats.actionClicks + 1
            check(App.table.riichiMode == true, "riichi declaration mode entered")
            stats.riichiModes = stats.riichiModes + 1
            local item = tileItem(function(d) return d.meta and d.meta.type == "riichi" and d.meta.tile == act.tile end)
            check(item ~= nil, "riichi candidate tile glow available")
            clickTile(item, "riichi tile"); stats.tileClicks = stats.tileClicks + 1
            check(App.table.riichiMode == false, "riichi mode cleared after declaration")
          elseif act.type == "discard" then
            local item = tileItem(function(d) return d.meta and d.meta.type == "discard" and d.meta.tile == act.tile end)
            clickTile(item, "discard tile " .. tostring(act.tile)); stats.tileClicks = stats.tileClicks + 1
          else
            local okA, errA = ses:RequestAction(act)
            if not okA then error("unusual discard action failed: " .. tostring(errA)) end
            stats.actionClicks = stats.actionClicks + 1
          end
        elseif st.phase == "claim" then
          stats.claims = stats.claims + 1
          -- Claim choices live in the tile-combination chooser (claimBar), not in the normal action bar.
          local target = claimByAction(act)
          local what = act.type .. (act.type == "chi" and (" " .. tostring(act.seq) .. "-" .. tostring(act.seq + 2)) or "")
          if target then
            local tiles = 0
            for _, spec in ipairs(App.table.claimButtons) do if spec == target and spec.claimSpec and spec.claimSpec.cells then tiles = #spec.claimSpec.cells end end
            check(tiles >= 1 or act.type == "pass", "claim choice shows tile combination for " .. what, tiles)
            clickBtn(target, what); stats.actionClicks = stats.actionClicks + 1
          else
            local okA, errA = ses:RequestAction(act)
            if not okA then error("claim action failed: " .. errA) end
            stats.actionClicks = stats.actionClicks + 1
          end
        else
          local okA, errA = ses:RequestAction(act)
          if not okA then error("unexpected action failed: " .. tostring(errA)) end
          stats.actionClicks = stats.actionClicks + 1
        end
      end
    end
    UI:Advance(0.75)
    App:OnTick()
    if ses and ses.OnTick then ses:OnTick(UI.time) end
    stats.ticks = stats.ticks + 1
    if not ses.room then error("room vanished mid game") end
  end
end)
if not ok then
  failed = failed + 1
  print("FLOW ERROR: " .. tostring(err))
  local st = ses.game and ses.game.state
  print("state: phase=" .. tostring(st and st.phase) .. " turn=" .. tostring(st and st.turnSeat) .. " riichiMode=" .. tostring(App.table.riichiMode) .. " resultShown=" .. tostring(App.result.frame:IsShown()))
end
check(ok, "full local practice game ran without Lua errors")
check(ses.game and ses.game.state.phase == "gameEnd", "tonpuusen reached gameEnd", ses.game and ses.game.state.phase)
if ses.game and ses.game.state.phase == "gameEnd" then
  local gr = ses.game.state.gameResult
  check(gr ~= nil and #gr.ranking == 4, "gameResult ranking present")
  print("GAME RESULT reason=" .. tostring(gr and gr.reason) .. " scores=" .. table.concat(gr and gr.scores or {}, ",") .. " ranking=" .. table.concat(gr and gr.ranking or {}, ","))
  check(App.result.frame:IsShown(), "final ranking overlay shown")
  check(App.table.view:IsShown(), "table behind final overlay")
  check(App.lobby.view:IsShown() == false, "lobby hidden at game end")
  check(App.result.btnPrimary:IsShown(), "host has rematch button")
  check(App.result.btnSecondary:IsShown(), "host has leave/return button")
  local before = ses.game
  clickBtn(App.result.btnPrimary, "rematch")
  check(ses.room ~= nil and ses.room.localPractice, "rematch keeps practice room")
  check(ses.game ~= before and ses.game.state.phase == "discard", "rematch starts a fresh game")
  check(App.result.frame:IsShown() == false, "result overlay hidden after rematch")
  check(App.table.view:IsShown(), "table shown for rematch")
  -- leave through the slash command path
  App:OnSlash("leave")
  check(ses.room == nil, "leave clears the room")
  check(App.lobby.view:IsShown(), "welcome lobby shown after leaving")
  check(App.table.view:IsShown() == false, "table hidden after leaving")
  check(App.result.frame:IsShown() == false, "result hidden after leaving")
  App:OnSlash("help")
  check(App.helpShown == true and App.helpFrame:IsShown(), "help slash command opens help overlay")
  App:ToggleHelp(false)
  check(App.helpShown == false and App.helpFrame:IsShown() == false, "help overlay closes")
  App:OnSlash("reset")
  check(passed > 0, "reset slash command handled")
end

print(string.format("FLOW STATS ticks=%d tileClicks=%d actionClicks=%d advances=%d riichi=%d handEnds=%d wins=%d draws=%d claims=%d",
  stats.ticks, stats.tileClicks, stats.actionClicks, stats.advanceClicks, stats.riichiModes, stats.handEnds, stats.wins, stats.draws, stats.claims))
print(string.format("UI FLOW: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
