-- Riichi Table - UI tests for nagashi mangan result screen
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local UI = dofile(root .. "/tests/ui_mock.lua")
local App, Session, Game, Util = UI.App, UI.Session, UI.Game, UI.Util
local Hand = UI.ns.Hand
local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and (" [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function hasText(s, needle) return type(s) == "string" and s:find(needle, 1, true) ~= nil end
local function cid(t, copy) return (t - 1) * 4 + ((copy or 1) - 1) end
local function hand(spec)
  local out = {}; for _, e in ipairs(spec) do for c = 1, (e[2] or 1) do out[#out + 1] = cid(e[1], c) end end; table.sort(out); return out
end
local function junkHand() return hand({{1},{4},{7},{10},{13},{16},{19},{22},{25},{28},{30},{32},{33}}) end
local function tenpaiHand() return hand({{10},{11},{12},{13},{14},{15},{16},{17},{18},{25},{26},{22,2}}) end
local function discards(spec)
  local out = {}
  for i, e in ipairs(spec) do
    local t, called; if type(e) == "table" then t = e[1]; called = e.called == true else t = e; called = false end
    out[#out + 1] = { tile = cid(t, (i - 1) % 4 + 1), tsumogiri = false, riichi = false, called = called }
  end
  return out
end

UI.time = 75000
local env = {
  myId = "你", clock = function() return UI.time end,
  getGroupIds = function() return {} end, inGroup = function() return false end,
  newRoomId = function() return "LOCAL" end, newSeed = function() return 880041 end,
  notify = function() end, onChange = function(s) App:OnSessionChanged(s) end,
  comm = { sendGroup = function() end, sendWhisper = function() end },
}
local ses = Session.new(env)
App.session = ses; App.lobby.session = ses; App.table.session = ses; App.result.session = ses
App.root:Show(); App.helpShown = false; App:Refresh()
local rules = { length = "tonpuusen", aka = true, kuitan = true, startScore = 25000 }
check(ses:CreateLocalPractice(rules), "nagashi UI: practice started")
App:Refresh()
local result = App.result
local serial = 0
local function finishNagashi(t)
  serial = serial + 1
  local g = Game.new(990300 + serial, ses.room.members, rules)
  local st = g.state
  st.phase = "discard"; st.turnSeat = 1; st.drawnTile = nil; st.lastDrawSource = "normal"
  st.roundWind = 0; st.handNumber = 1; st.dealerSeat = t.dealerSeat or 1; st.honba = t.honba or 0; st.riichiSticks = t.riichiSticks or 0
  st.scores = Util.arrayCopy(t.scores or { 25000, 25000, 25000, 25000 })
  st.hands = { Util.arrayCopy(t.hands[1]), Util.arrayCopy(t.hands[2]), Util.arrayCopy(t.hands[3]), Util.arrayCopy(t.hands[4]) }
  st.melds = { {}, {}, {}, {} }; st.discards = { t.discards[1], t.discards[2], t.discards[3], t.discards[4] }
  st.liveWall = {}; for i = 1, 10 do st.liveWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.deadWall = {}; for i = 1, 14 do st.deadWall[i] = cid(31, (i - 1) % 4 + 1) end
  st.doraIndicators = { cid(4, 1) }; st.totalKans = 0; st.rinshanUsed = 0
  st.riichi = { 0, 0, 0, 0 }; st.ippatsu = { false, false, false, false }
  st.riichiNew = { false, false, false, false }; st.riichiWaits = { nil, nil, nil, nil }
  st.tempFuriten = { false, false, false, false }; st.permFuriten = { false, false, false, false }
  st.hasDiscarded = { true, true, true, true }; st.anyCall = false; st.pending = nil; st.suukaikanPending = false
  st.handResult = nil; st.gameResult = nil; st.claimSerial = 0; st.handSerial = 1
  g:finishDraw(t.reason or "exhaustive")
  ses.game = g; ses.gameId = "GNAGASHI" .. tostring(serial); ses.seq = 1; ses.mySeat = 1
  ses.autoSeats = { [2] = true, [3] = true, [4] = true }
  App:Refresh()
  return g, g.state.handResult
end

print("== single non-dealer nagashi result screen ==")
do
  local g, res = finishNagashi({
    dealerSeat = 1, honba = 2, riichiSticks = 2,
    hands = { junkHand(), junkHand(), junkHand(), tenpaiHand() },
    discards = { discards({ 1, 4 }), discards({ 1, 9, 10, 18, 19, 27, 28, 29, 32 }), discards({ 2, 6 }), discards({ 3, 7 }) },
  })
  check(result.frame:IsShown(), "result overlay shown at handEnd")
  eq(result.title:GetText(), "流局满贯", "result title says 流局满贯")
  check(hasText(result.subtitle:GetText(), "流局满贯 1 人") and hasText(result.subtitle:GetText(), "听牌 1 人"), "subtitle counts nagashi winner and actual tenpai", result.subtitle:GetText())
  check(hasText(result.drawCenter:GetText(), "流局满贯：") and hasText(result.drawCenter:GetText(), ses:GetSeatDisplayName(2)), "draw center names seat2 nagashi winner", result.drawCenter:GetText())
  check(hasText(result.summary:GetText(), "流局满贯 1 人") and hasText(result.summary:GetText(), "满贯自摸清偿"), "summary explains mangan tsumo settlement replacing noten payments", result.summary:GetText())
  check(hasText(result.payment:GetText(), "子 8,000 / 庄 12,000") and hasText(result.payment:GetText(), "不计本场棒") and hasText(result.payment:GetText(), "供托保留"), "payment explains amounts, no honba, sticks retained", result.payment:GetText())
  eq(result.board[2].delta:GetText(), "流满 +8,000", "winner delta shows 流满 tag +8000")
  eq(result.board[1].delta:GetText(), "不听 -4,000", "dealer noten tag/delta shows -4000")
  eq(result.board[3].delta:GetText(), "不听 -2,000", "nondealer noten pays 2000")
  eq(result.board[4].delta:GetText(), "听牌 -2,000", "tenpai nondealer still pays 2000 in nagashi settlement")
  eq(result.board[2].score:GetText(), "33,000", "winner score after +8000"); eq(result.board[1].score:GetText(), "21,000", "dealer score after -4000")
  check(hasText(result.note:GetText(), "约 6 秒后自动继续"), "local practice auto-continue note preserved")
  eq(res.riichiSticks, 2, "riichi sticks retained in result"); eq(g.state.riichiSticks, 2, "state sticks retained")
  UI:Capture("nagashi_result")
end

print("== multiple nagashi winners + existing result display ==")
do
  local g, res = finishNagashi({
    dealerSeat = 1, honba = 2, riichiSticks = 3,
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10, 18, 19, 27, 28 }), discards({ 2, 5 }), discards({ 1, 9, 10, 18, 19, 27, 28 }), discards({ 4, 7 }) },
  })
  eq(result.title:GetText(), "流局满贯", "multiple: title 流局满贯")
  check(hasText(result.subtitle:GetText(), "流局满贯 2 人"), "multiple: subtitle counts two winners", result.subtitle:GetText())
  check(hasText(result.drawCenter:GetText(), ses:GetSeatDisplayName(1)) and hasText(result.drawCenter:GetText(), ses:GetSeatDisplayName(3)), "multiple: names both dealer and nondealer winners", result.drawCenter:GetText())
  check(hasText(result.payment:GetText(), "多人成立分别清算相抵"), "multiple: payment note explains multiple-winner netting", result.payment:GetText())
  eq(result.board[1].delta:GetText(), "流满 +8,000", "multiple: dealer winner net +8000"); eq(result.board[3].delta:GetText(), "流满 +4,000", "multiple: nondealer winner net +4000")
  eq(result.board[2].delta:GetText(), "不听 -6,000", "multiple: seat2 net -6000"); eq(result.board[4].delta:GetText(), "不听 -6,000", "multiple: seat4 net -6000")
  eq(result.board[1].score:GetText(), "33,000", "multiple: dealer net score 33000"); eq(result.board[3].score:GetText(), "29,000", "multiple: seat3 net score 29000")
  eq(res.deltas[1] + res.deltas[3] + res.deltas[2] + res.deltas[4], 0, "multiple: net sum zero"); eq(g.state.riichiSticks, 3, "multiple: sticks retained")
  UI:Capture("nagashi_multi")
end

print("== ordinary exhaustive draw and abortive draw keep their existing presentation ==")
do
  local g = finishNagashi({
    dealerSeat = 1, hands = { junkHand(), junkHand(), junkHand(), tenpaiHand() },
    discards = { discards({ 2, 5 }), discards({ 3, 6 }), discards({ 4, 7 }), discards({ 8, 11 }) },
  })
  eq(result.title:GetText(), "流 局", "ordinary draw keeps 流 局 title"); check(not hasText(result.summary:GetText(), "流局满贯"), "ordinary draw summary has no nagashi wording", result.summary:GetText())
  check(hasText(result.payment:GetText(), "听牌者各 +"), "ordinary draw keeps noten payment text", result.payment:GetText()); eq(result.board[4].delta:GetText(), "听牌 +3,000", "ordinary draw tenpai receives 3000")
  local g2 = finishNagashi({
    dealerSeat = 1, reason = "suukaikan",
    hands = { junkHand(), junkHand(), junkHand(), junkHand() },
    discards = { discards({ 1, 9, 10 }), discards({ 1, 9, 10 }), discards({ 1, 9, 10 }), discards({ 1, 9, 10 }) },
  })
  eq(result.title:GetText(), "流 局", "abortive draw keeps 流 局 title"); eq(result.drawCenter:GetText(), "途中流局 · 不支付听牌料", "abortive draw center unchanged")
  check(not hasText(result.summary:GetText(), "流满") and not hasText(result.payment:GetText(), "满贯自摸"), "abortive draw never shows nagashi settlement", result.summary:GetText() .. " / " .. result.payment:GetText())
end

print(string.format("UI NAGASHI: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
