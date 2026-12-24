-- Riichi Table - core rules tests (run: lua tests/core_tests.lua)
local root = "."
if arg and arg[0] then root = arg[0]:match("^(.*)/tests/[^/]+$") or "." end
local ns = {}
local function load(f) assert(loadfile(root .. "/RiichiTable/" .. f))("RiichiTable", ns) end
load("Core/Util.lua"); load("Core/Constants.lua"); load("Core/Hand.lua"); load("Core/Scoring.lua")
local Hand, Scoring = ns.Hand, ns.Scoring

local passed, failed = 0, 0
local function check(cond, name, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function eq(actual, expected, name)
  check(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function nid(t, copy) return (t - 1) * 4 + (copy or 1) end
local function redid(t) return (t - 1) * 4 end
-- spec: array of {type, count} or {type, count, red=true}; consecutive physical copies, non-red by default
local function hand(spec)
  local out = {}
  for _, e in ipairs(spec) do
    local t, n, red = e[1], e[2] or 1, e[3]
    local start = red and 0 or 1
    for i = 0, n - 1 do out[#out + 1] = (t - 1) * 4 + start + i end
  end
  return out
end
local function yakuHans(score, name)
  for _, y in ipairs(score.yaku) do if y.name == name then return y.han or 1 end end
  return nil
end
local function hasYaku(score, name) return yakuHans(score, name) ~= nil end
local function score(concealed, winType, opts, melds)
  opts = opts or {}
  opts.concealed = concealed; opts.melds = melds or opts.melds or {}; opts.winTileType = winType; opts.winTileId = opts.winTileId or concealed[#concealed]
  if opts.seatWindType == nil then opts.seatWindType = 29 end -- South
  if opts.roundWindType == nil then opts.roundWindType = 28 end -- East
  if opts.doraIndicators == nil then opts.doraIndicators = {} end
  if opts.aka == nil then opts.aka = false end
  if opts.kuitan == nil then opts.kuitan = true end
  return Scoring.scoreWin(opts), opts
end

print("== hand shapes ==")
local h = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{23,2}})
local w = Hand.waitsFromIds(h, 0)
eq(#w, 2, "pinfu shape waits count"); eq(w[1], 10, "wait 1p"); eq(w[2], 13, "wait 4p")
eq(Hand.shanten(Hand.idsToCounts(h), 0), 0, "tenpai shanten 0")
local h14 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{13},{23,2}})
eq(Hand.shanten(Hand.idsToCounts(h14), 0), -1, "complete 14-tile hand shanten -1")
check(Hand.isWinningShape(Hand.idsToCounts(h14), 0), "standard win shape")
local ch = hand({{2,2},{3,2},{4,2},{12,2},{13,2},{24,2},{23}})
eq(Hand.shanten(Hand.idsToCounts(ch), 0), 0, "chiitoi tenpai")
eq(Hand.getWaits(Hand.idsToCounts(ch), 0)[1], 23, "chiitoi wait 5s")
eq(Hand.shanten(Hand.idsToCounts(hand({{2,2},{3,2},{4,2},{12,2},{13,2},{24,2},{23,2}})), 0), -1, "chiitoi complete -1")
local ko = hand({{1},{9},{10},{18},{19},{27},{28},{29},{30},{31},{32},{33},{34}})
eq(Hand.shanten(Hand.idsToCounts(ko), 0), 0, "kokushi 13-sided tenpai")
eq(#Hand.getWaits(Hand.idsToCounts(ko), 0), 13, "kokushi 13 waits")
eq(Hand.shanten(Hand.idsToCounts(hand({{1},{9},{10},{18},{19},{27},{28,2},{30},{31},{32},{33}})), 0), 1, "kokushi 12 types with pair = 1 shanten")
local s1 = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{13},{22},{24}})
eq(Hand.shanten(Hand.idsToCounts(s1), 0), 1, "1-shanten (3 melds, 2 taatsu, no pair)")
local s2 = hand({{1},{2},{3},{4},{5},{6},{11},{13},{21},{23},{28,2},{32}})
eq(Hand.shanten(Hand.idsToCounts(s2), 0), 1, "1-shanten with pair")
local so = hand({{2},{3},{4},{5},{6},{7},{11},{12},{23,2}})
eq(Hand.shanten(Hand.idsToCounts(so), 1), 0, "open hand tenpai (meld count 1)")
local so2 = hand({{2},{3},{4},{10},{12},{25},{27}})
eq(Hand.shanten(Hand.idsToCounts(so2), 2), 1, "open hand with 2 melds fixed (1-shanten)")
local decs = Hand.decomposeStandard(Hand.idsToCounts(h14), 0)
check(#decs >= 1, "decompose standard returns results")
local foundPair = false
for _, d in ipairs(decs) do if d.pair == 23 then foundPair = true end end
check(foundPair, "decomposition has pair 5s")
eq(Hand.sequenceWait(1, 3), "penchan", "123 win 3 penchan")
eq(Hand.sequenceWait(7, 9), "ryanmen", "789 win 9 ryanmen")
eq(Hand.sequenceWait(7, 7), "penchan", "789 win 7 penchan")
eq(Hand.sequenceWait(2, 3), "kanchan", "234 win 3 kanchan")
eq(Hand.sequenceWait(3, 5), "ryanmen", "345 win 5 ryanmen")

print("== scoring basics ==")
local sc = score(h14, 13, {isTsumo = true})
eq(sc.han, 4, "pinfu tsumo ittsu han"); eq(sc.fu, 20, "pinfu tsumo fu"); eq(sc.limit, nil, "no limit"); eq(sc.base, 1280, "base 1280")
check(hasYaku(sc, "门前清自摸和") and hasYaku(sc, "平和") and hasYaku(sc, "一气通贯"), "pinfu tsumo yaku")
eq(sc.points.tsumoNonDealerDealerPay, 2600, "nondealer tsumo dealer pay"); eq(sc.points.tsumoNonDealerOtherPay, 1300, "nondealer tsumo other pay")
sc = score(h14, 13, {riichi = 1, ippatsu = true})
eq(sc.han, 5, "pinfu ron han"); eq(sc.fu, 30, "pinfu ron fu"); eq(sc.limit, "满贯", "mangan"); eq(sc.base, 2000, "mangan base"); eq(sc.points.ronNonDealer, 8000, "mangan nondealer ron")

local tanyaoHand = hand({{2},{3},{4},{3},{4},{5},{13},{14},{15},{24},{25},{26},{14,2}})
sc = score(tanyaoHand, 13)
eq(sc.han, 2, "tanyao pinfu han"); eq(sc.fu, 30, "tanyao pinfu fu"); eq(sc.base, 480, "tanyao pinfu base"); eq(sc.points.ronNonDealer, 2000, "tanyao pinfu ron rounds to 2000")
check(hasYaku(sc, "断幺九") and hasYaku(sc, "平和"), "tanyao pinfu yaku")

local c7 = hand({{2,2},{3,2},{4,2},{6,2},{7,2},{11,2},{23,2}})
sc = score(c7, 11)
eq(sc.han, 3, "chiitoi tanyao han"); eq(sc.fu, 25, "chiitoi fu"); eq(sc.base, 800, "chiitoi base"); eq(sc.points.ronNonDealer, 3200, "chiitoi ron")
check(hasYaku(sc, "七对子") and hasYaku(sc, "断幺九"), "chiitoi yaku")

local c7h = hand({{1,2},{9,2},{28,2},{29,2},{30,2},{31,2},{32,2}})
sc = score(c7h, 32)
eq(sc.han, 7, "chiitoi honroutou honitsu han"); eq(sc.limit, "跳满", "haneman limit"); eq(sc.base, 3000, "haneman base")
check(hasYaku(sc, "混老头") and hasYaku(sc, "混一色") and hasYaku(sc, "七对子"), "chiitoi honroutou honitsu yaku")

local kok = hand({{1},{9},{10},{18},{19},{27},{28,2},{29},{30},{31},{32},{33},{34}})
sc = score(kok, 1)
eq(sc.yakuman, 1, "kokushi single wait yakuman"); eq(sc.base, 8000, "kokushi base"); eq(sc.points.ronNonDealer, 32000, "kokushi ron"); check(hasYaku(sc, "国士无双") and not hasYaku(sc, "国士无双十三面"), "kokushi single-wait yaku name")
local scd = score(kok, 1, {isTsumo = true, riichi = 1, doraIndicators = {nid(1, 1)}})
eq(scd.base, 8000, "kokushi ignores dora/riichi"); eq(scd.yakuman, 1, "kokushi tsumo with riichi+tenhou? single")
sc = score(kok, 28)
eq(sc.yakuman, 2, "kokushi 13-sided double yakuman"); eq(sc.limit, "2倍役满", "kokushi 13-sided label"); eq(sc.base, 16000, "kokushi 13-sided base"); eq(sc.points.ronNonDealer, 64000, "kokushi 13-sided ron"); check(hasYaku(sc, "国士无双十三面") and not hasYaku(sc, "国士无双"), "kokushi 13-sided yaku name")

local d3 = hand({{32,3},{33,3},{34,3},{28,3},{29,2}})
sc = score(d3, 29)
eq(sc.yakuman, 4, "double suuankou tanki + daisangen + tsuuiisou count"); eq(sc.limit, "4倍役满", "quadruple yakuman label"); eq(sc.base, 32000, "quadruple yakuman base"); eq(sc.points.ronNonDealer, 128000, "quadruple yakuman ron")
check(hasYaku(sc, "大三元") and hasYaku(sc, "字一色") and hasYaku(sc, "四暗刻单骑"), "double suuankou tanki stacks with other yakuman")
sc = score(d3, 28, {isTsumo = true})
eq(sc.yakuman, 3, "triple yakuman count on tsumo shanpon"); eq(sc.limit, "3倍役满", "triple yakuman label"); eq(sc.base, 24000, "triple yakuman base"); eq(sc.points.ronNonDealer, 96000, "triple yakuman ron")
check(hasYaku(sc, "大三元") and hasYaku(sc, "字一色") and hasYaku(sc, "四暗刻"), "triple yakuman names")

local shan = hand({{2,3},{3,3},{12,3},{28,2},{29,3}})
sc = score(shan, 29, {seatWindType = 30, roundWindType = 28})
eq(sc.yakuman, 0, "shanpon ron not suuankou"); eq(sc.han, 4, "toitoi+sanankou han"); eq(sc.fu, 50, "fu 50"); eq(sc.limit, "满贯", "4 han 50 fu mangan")
check(hasYaku(sc, "对对和") and hasYaku(sc, "三暗刻"), "toitoi sanankou names")

local tanki = hand({{2,3},{3,3},{12,3},{32,3},{28,2}})
sc = score(tanki, 28, {seatWindType = 30, roundWindType = 28})
eq(sc.yakuman, 2, "suuankou tanki double yakuman"); eq(sc.limit, "2倍役满", "suuankou tanki label"); eq(sc.base, 16000, "suuankou tanki base"); check(hasYaku(sc, "四暗刻单骑") and not hasYaku(sc, "四暗刻"), "suuankou tanki name")
sc = score(tanki, 2, {isTsumo = true, seatWindType = 30, roundWindType = 28})
eq(sc.yakuman, 1, "suuankou tsumo shanpon single yakuman"); check(hasYaku(sc, "四暗刻") and not hasYaku(sc, "四暗刻单骑"), "suuankou tsumo shanpon name")

local chn = hand({{1,3},{2},{3},{4},{5,2},{6},{7},{8},{9,3}})
sc = score(chn, 5)
eq(sc.yakuman, 2, "pure chuuren double yakuman"); eq(sc.limit, "2倍役满", "pure chuuren label"); eq(sc.base, 16000, "pure chuuren base"); check(hasYaku(sc, "纯正九莲宝灯") and not hasYaku(sc, "九莲宝灯"), "pure chuuren name")
sc = score(chn, 1)
eq(sc.yakuman, 1, "ordinary chuuren single yakuman"); check(hasYaku(sc, "九莲宝灯") and not hasYaku(sc, "纯正九莲宝灯"), "ordinary chuuren name"); eq(sc.base, 8000, "chuuren base")
local pure9 = hand({{1,3},{2},{3},{4},{5},{6},{7},{8},{9,3}})
pure9[#pure9 + 1] = 0 -- fourth physical 1m (id 0; helper copy=4 would spill to the next type)
sc = score(pure9, 1)
eq(sc.yakuman, 2, "pure chuuren on nine-sided wait from 111...999"); check(hasYaku(sc, "纯正九莲宝灯"), "pure chuuren 1m winning tile")

-- Daisuushii is a double yakuman and stacks with other yakuman (e.g. tsuuiisou).
local dais = hand({{28,3},{29,3},{30,3},{31,3},{32,2}})
sc = score(dais, 32, {seatWindType = 29, roundWindType = 28})
eq(sc.yakuman, 5, "daisuushii double + tsuuiisou + suuankou tanki double"); eq(sc.limit, "5倍役满", "daisuushii stack label"); eq(sc.base, 40000, "daisuushii stack base"); eq(sc.points.ronNonDealer, 160000, "daisuushii stack ron")
check(hasYaku(sc, "大四喜") and hasYaku(sc, "字一色") and hasYaku(sc, "四暗刻单骑"), "daisuushii and tsuuiisou names")
-- With one open wind pon, daisuushii (2) + tsuuiisou (1) = 3倍役满 and no suuankou.
local daisOpen = hand({{29,3},{30,3},{31,3},{32,2}})
local daisPon = { kind = "pon", tiles = { nid(28,1), nid(28,2), nid(28,3) }, t = 28 }
sc = score(daisOpen, 32, {seatWindType = 29, roundWindType = 28}, {daisPon})
eq(sc.yakuman, 3, "open daisuushii double + tsuuiisou"); eq(sc.limit, "3倍役满", "open daisuushii stack label"); eq(sc.base, 24000, "open daisuushii stack base")
check(hasYaku(sc, "大四喜") and hasYaku(sc, "字一色") and not hasYaku(sc, "四暗刻单骑") and not hasYaku(sc, "四暗刻"), "open daisuushii names")

local doraHand = hand({{2},{3},{4},{3},{4},{5},{13},{14},{15},{24},{25},{26},{14,2}})
sc = score(doraHand, 13, {riichi = 1, doraIndicators = {nid(3, 1)}, uraIndicators = {nid(13, 1)}})
eq(sc.han, 8, "riichi tanyao pinfu + dora2 + ura3"); eq(sc.limit, "倍满", "baiman"); eq(sc.base, 4000, "baiman base"); eq(sc.points.ronNonDealer, 16000, "baiman ron")
eq(yakuHans(sc, "宝牌"), 2, "dora han 2"); eq(yakuHans(sc, "里宝牌"), 3, "ura han 3"); eq(yakuHans(sc, "赤宝牌"), nil, "no red han")

local akaHand = { nid(2,1), nid(3,1), nid(4,1), nid(3,2), nid(4,2), nid(5,1), nid(13,1), redid(14), nid(15,1), nid(24,1), nid(25,1), nid(26,1), nid(14,2), nid(14,3) }
sc = score(akaHand, 13, {aka = true})
eq(sc.akaHan, 1, "aka dora counted once"); check(yakuHans(sc, "赤宝牌") == 1, "aka yaku entry"); eq(sc.han, 3, "tanyao + pinfu + aka")
sc = score(akaHand, 13, {aka = false})
eq(sc.akaHan or 0, 0, "aka ignored when rule disabled")

local noYaku = hand({{1},{2},{3},{4},{5},{6},{16},{17},{18},{19},{20},{21},{28,2}})
sc = score(noYaku, 28, {doraIndicators = {nid(3, 1)}})
eq(sc, nil, "no yaku with only dora returns nil")

local fuHand = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{11},{12},{13},{34,2}})
sc = score(fuHand, 12)
eq(sc.han, 2, "ittsu only han"); eq(sc.fu, 40, "kanchan + value pair + menzen ron = 40 fu"); eq(sc.limit, nil, "2 han 40 fu no limit"); eq(sc.base, 640, "2 han 40 fu base"); eq(sc.points.ronNonDealer, 2600, "2 han 40 fu ron")

local dblWind = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12},{28,2}})
sc = score(dblWind, 12, {seatWindType = 28, roundWindType = 28})
eq(sc.fu, 40, "double wind pair + penchan = 40 fu"); eq(sc.han, 2, "ittsu 2 han")

local ronTrip = hand({{1,3},{2,3},{12},{13},{14},{25},{26},{27},{17,2}})
sc = score(ronTrip, 1, {riichi = 1, doraIndicators = {}})
eq(sc.fu, 40, "ron-completed terminal triplet counts open (40 fu, not 50)"); eq(sc.han, 1, "riichi only")

local openMeld = { kind = "pon", tiles = { nid(26,1), nid(26,2), nid(26,3) }, t = 26 }
local openHand = hand({{2},{3},{4},{5},{6},{7},{11},{12},{13},{23,2}})
sc = score(openHand, 13, {kuitan = true}, {openMeld})
eq(sc.han, 1, "open tanyao"); eq(sc.fu, 30, "open no-fu shape rounds to 30"); eq(sc.yaku[1].name, "断幺九", "open tanyao name")
sc = score(openHand, 13, {kuitan = false}, {openMeld})
eq(sc, nil, "kuitan off rejects open tanyao only")
sc = score(openHand, 23, {kuitan = true}, {openMeld})
check(sc ~= nil and sc.fu == 30, "open tanki fu 30")

print("== yaku combinations ==")
local sansh = hand({{1},{2},{3},{10},{11},{12},{19},{20},{21},{4},{5},{6},{14,2}})
sc = score(sansh, 12)
eq(sc.han, 2, "sanshoku closed han"); eq(sc.fu, 40, "sanshoku fu (penchan)"); check(hasYaku(sc, "三色同顺"), "sanshoku name")

local chi123p = { kind = "chi", tiles = { nid(10,1), nid(11,1), nid(12,1) }, start = 1 }
local sanshOpen = hand({{1},{2},{3},{19},{20},{21},{4},{5},{6},{11,2}})
sc = score(sanshOpen, 21, {}, {chi123p})
eq(sc.han, 1, "sanshoku open 1 han"); check(hasYaku(sc, "三色同顺") and yakuHans(sc, "三色同顺") == 1, "open sanshoku reduced")

local chi123m = { kind = "chi", tiles = { nid(1,1), nid(2,1), nid(3,1) }, start = 1 }
local ittsuOpen = hand({{4},{5},{6},{7},{8},{9},{11},{12},{13},{23,2}})
sc = score(ittsuOpen, 13, {}, {chi123m})
eq(sc.han, 1, "ittsu open 1 han"); eq(sc.fu, 30, "open ittsu fu 30"); check(yakuHans(sc, "一气通贯") == 1, "open ittsu reduced")

local chanta = hand({{1},{2},{3},{7},{8},{9},{10},{11},{12},{25},{26},{27},{28,2}})
sc = score(chanta, 12)
eq(sc.han, 2, "chanta closed 2 han"); check(hasYaku(sc, "混全带幺九") and not hasYaku(sc, "纯全带幺九"), "chanta vs junchan (honor pair)"); eq(sc.fu, 40, "chanta fu 40 with round wind pair East + penchan")

local junchan = hand({{1},{2},{3},{7},{8},{9},{10},{11},{12},{25},{26},{27},{10,2}})
sc = score(junchan, 12)
eq(sc.han, 3, "junchan closed 3 han"); check(hasYaku(sc, "纯全带幺九") and not hasYaku(sc, "混全带幺九"), "junchan name"); eq(sc.fu, 40, "junchan fu 40")

local honitsu = hand({{1},{2},{3},{4},{5},{6},{7},{8},{9},{28,3},{5,2}})
sc = score(honitsu, 5)
eq(sc.han, 6, "honitsu3 + ittsu2 + round east1"); eq(sc.limit, "跳满", "haneman"); eq(sc.fu, 40, "honitsu fu 40")
check(hasYaku(sc, "混一色") and yakuHans(sc, "混一色") == 3 and hasYaku(sc, "一气通贯") and yakuHans(sc, "场风·东") == 1, "honitsu yaku details")

local chinitsu = hand({{1},{2},{3},{2},{3},{4},{4},{5},{6},{7},{8},{9},{5,2}})
sc = score(chinitsu, 4)
eq(sc.han, 9, "chinitsu6 + pinfu1 + ittsu2"); eq(sc.limit, "倍满", "baiman"); eq(sc.fu, 30, "pinfu ron 30 fu")
check(yakuHans(sc, "清一色") == 6 and hasYaku(sc, "平和") and hasYaku(sc, "一气通贯"), "chinitsu yaku")

local hr = hand({{1,3},{9,3},{10,3},{19,3},{28,2}})
sc = score(hr, 1, {seatWindType = 29, roundWindType = 28})
eq(sc.han, 6, "toitoi2 + sanankou2 + honroutou2"); eq(sc.fu, 60, "honroutou fu 60"); eq(sc.limit, "跳满", "haneman 6 han")
check(hasYaku(sc, "混老头") and hasYaku(sc, "对对和") and hasYaku(sc, "三暗刻"), "honroutou set")

local shous = hand({{32,3},{33,3},{1},{2},{3},{4},{5},{6},{34,2}})
sc = score(shous, 3)
check(hasYaku(sc, "小三元") and not hasYaku(sc, "大三元"), "shousangen detected"); eq(sc.yakuman, 0, "shousangen not yakuman")
check(yakuHans(sc, "役牌·白") == 1 and yakuHans(sc, "役牌·发") == 1, "dragon yakuhai")

local noRiichiUra = score(doraHand, 13, {doraIndicators = {nid(3, 1)}, uraIndicators = {nid(13, 1)}})
eq(noRiichiUra.uraHan or 0, 0, "ura dora not counted without riichi")

local kaz = hand({{2,2},{3,2},{4,2},{5,2},{6,2},{7,2},{8,2}})
sc = score(kaz, 7, {riichi = 1, ippatsu = true, isTsumo = true})
eq(sc.kazoe, true, "kazoe flag"); eq(sc.limit, "累计役满", "kazoe label"); eq(sc.han, 14, "kazoe han"); eq(sc.base, 8000, "kazoe base"); eq(sc.points.tsumoNonDealerDealerPay, 16000, "kazoe tsumo dealer pay"); eq(sc.points.tsumoNonDealerOtherPay, 8000, "kazoe tsumo other pay")
check(hasYaku(sc, "二杯口") and hasYaku(sc, "清一色") and hasYaku(sc, "断幺九") and hasYaku(sc, "平和"), "kazoe yaku composition")

local tenhouK = score(kok, 28, {tenhou = true, isTsumo = true})
eq(tenhouK.yakuman, 3, "tenhou + kokushi 13-sided triple yakuman"); eq(tenhouK.limit, "3倍役满", "tenhou kokushi limit"); eq(tenhouK.base, 24000, "tenhou kokushi base"); check(hasYaku(tenhouK, "天和") and hasYaku(tenhouK, "国士无双十三面"), "tenhou kokushi 13-sided names")
local tenhouK1 = score(kok, 1, {tenhou = true, isTsumo = true})
eq(tenhouK1.yakuman, 2, "tenhou + kokushi single-wait double yakuman"); check(hasYaku(tenhouK1, "天和") and hasYaku(tenhouK1, "国士无双"), "tenhou kokushi single-wait names")

sc = score(h14, 13, {isTsumo = true, chiihou = true})
eq(sc.yakuman, 1, "chiihou yakuman"); check(hasYaku(sc, "地和"), "chiihou name")

print("== scoring boundaries ==")
local b, l = Scoring.limitFor(4, 30); eq(b, 1920, "4 han 30 fu base 1920"); eq(l, nil, "4h30f no limit")
b, l = Scoring.limitFor(4, 40); eq(b, 2000, "4h40f mangan"); eq(l, "满贯", "4h40f label")
b, l = Scoring.limitFor(3, 60); eq(b, 1920, "3h60f base"); b, l = Scoring.limitFor(3, 70); eq(b, 2000, "3h70f mangan")
b, l = Scoring.limitFor(5, 20); eq(b, 2000, "5 han mangan")
b, l = Scoring.limitFor(6, 30); eq(b, 3000, "6 han haneman"); eq(l, "跳满", "haneman label")
b, l = Scoring.limitFor(8, 30); eq(b, 4000, "8 han baiman")
b, l = Scoring.limitFor(11, 30); eq(b, 6000, "11 han sanbaiman")
local pts = Scoring.pointsForBase(1920); eq(pts.ronNonDealer, 7700, "1920 base nondealer ron 7700"); eq(pts.ronDealer, 11600, "1920 base dealer ron 11600")
pts = Scoring.pointsForBase(320); eq(pts.tsumoNonDealerDealerPay, 700, "320 base tsumo dealer pay 700"); eq(pts.tsumoNonDealerOtherPay, 400, "320 base tsumo other pay 400"); eq(pts.tsumoDealerEach, 700, "320 base dealer tsumo each 700")


print("== random seeding / entropy helpers ==")
do
  local Util = ns.Util
  eq(Util.hashText("riichi", 7), Util.hashText("riichi", 7), "hashText deterministic")
  check(Util.hashText("riichi", 7) ~= Util.hashText("riichj", 7), "hashText sensitive to input")
  local seenSeeds, distinct, inRange = {}, 0, true
  for i = 1, 2000 do
    local s = Util.newSeed("entropy-" .. tostring(i))
    if type(s) ~= "number" or s < 1 or s > 2147483646 or s ~= math.floor(s) then inRange = false end
    if not seenSeeds[s] then seenSeeds[s] = true; distinct = distinct + 1 end
  end
  check(inRange, "newSeed outputs integers in 1..2147483646")
  eq(distinct, 2000, "newSeed returns distinct seeds for distinct entropy")
  local a = Util.newSeed("same-entropy")
  local b = Util.newSeed("same-entropy")
  local c = Util.newSeed("same-entropy")
  check(a ~= b and b ~= c and a ~= c and a >= 1 and b >= 1 and c >= 1 and a <= 2147483646 and b <= 2147483646 and c <= 2147483646, "newSeed chains rolling state so identical entropy still yields fresh seeds", tostring(a) .. "," .. tostring(b) .. "," .. tostring(c))
  -- Entropy collector is optional-API safe in pure Lua and contains multiple fields when WoW globals exist.
  local text = Util.entropyText()
  check(type(text) == "string" and #text > 0, "entropyText builds a non-empty fingerprint without WoW globals")
end

print(string.format("\ncore tests: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
