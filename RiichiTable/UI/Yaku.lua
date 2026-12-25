-- Riichi Table - yaku encyclopedia overlay (text + complete example hands).
-- Opened from the help panel's 「役种一览」 button. Tile examples are rendered
-- with the same tile atlas as the table; each entry lists the full 14-tile
-- pattern (15-18 tiles when kan examples are shown).
local addonName, NS = ...
local Theme = NS.Theme
local Widgets = NS.Widgets
local Hand = NS.Hand
local TILES = NS.TILES

NS.UI = NS.UI or {}
local Yaku = {}
NS.UI.Yaku = Yaku

-- groups: array of tile-type groups (1..9 man, 10..18 pin, 19..27 sou,
-- 28 East, 29 South, 30 West, 31 North, 32 White, 33 Green, 34 Red).
-- Each group is rendered contiguously; a small gap separates groups.
Yaku.PAGES = {
  {
    title = "一番役 ①",
    items = {
      { name = "立直", tag = "1番", desc = "门清听牌时支付 1000 点宣言立直；之后超时自动摸切，仍可手点自摸或合法暗杠（须不改变听牌）。",
        groups = { {1,2,3}, {11,12,13}, {14,15,16}, {19,20,21}, {23,23} } },
      { name = "平和", tag = "1番", desc = "门清、四组顺子、非役牌将牌，并以两面听和牌；图示 123m 456m 789p 234s 55p。",
        groups = { {1,2,3}, {4,5,6}, {16,17,18}, {20,21,22}, {23,23} } },
      { name = "断幺九", tag = "1番", desc = "全手只含数牌 2～8，不含幺九牌与字牌；副露仍可成立（食断）。",
        groups = { {2,3,4}, {12,13,14}, {14,15,16}, {21,22,23}, {17,17} } },
      { name = "一杯口", tag = "1番", desc = "门清时有两组完全相同的顺子；图示 123m 重复两次 + 456p + 789s + 55s。",
        groups = { {1,2,3}, {1,2,3}, {13,14,15}, {25,26,27}, {23,23} } },
    },
  },
  {
    title = "一番役 ②",
    items = {
      { name = "役牌", tag = "1番", desc = "场风、自风或三元牌（白/发/中）的刻子各 1 番；连风牌可叠 2 番。图示为白刻子。",
        groups = { {1,2,3}, {13,14,15}, {25,26,27}, {32,32,32}, {23,23} } },
      { name = "门前清自摸和", tag = "1番", desc = "门前清状态下自摸和牌，+1 番；图示牌型为门清自摸形状，可复合其他役。",
        groups = { {2,3,4}, {12,13,14}, {15,16,17}, {20,21,22}, {24,24} } },
      { name = "一发", tag = "1番", desc = "立直后一巡内、无人鸣牌时和牌，+1 番；需先成立立直。",
        groups = { {1,2,3}, {4,5,6}, {16,17,18}, {22,23,24}, {25,25} } },
      { name = "岭上开花", tag = "1番", desc = "杠后从岭上牌自摸和牌，+1 番；图示含东暗杠共 15 张牌。",
        groups = { {28,28,28,28}, {2,3,4}, {13,14,15}, {22,23,24}, {25,25} } },
    },
  },
  {
    title = "一番役 ③ · 偶然役",
    items = {
      { name = "抢杠", tag = "1番", desc = "他家加杠的牌正好点和你的荣和，+1 番；优先于加杠成立。图示 5s 刻子为抢杠和牌张。",
        groups = { {1,2,3}, {13,14,15}, {25,26,27}, {23,23,23}, {17,17} } },
      { name = "海底摸月", tag = "1番", desc = "牌山最后一张牌自摸和牌，+1 番；仅限最后一张自摸。",
        groups = { {1,2,3}, {11,12,13}, {16,17,18}, {24,25,26}, {5,5} } },
      { name = "河底捞鱼", tag = "1番", desc = "牌山最后一张打出的牌放铳，荣和 +1 番；与海底摸月相对。",
        groups = { {2,3,4}, {12,13,14}, {19,20,21}, {24,25,26}, {25,25} } },
    },
  },
  {
    title = "二番役 ①",
    items = {
      { name = "两立直", tag = "2番", desc = "第一巡无人鸣牌时宣言立直（双立直），2 番；之后同样受立直限制。",
        groups = { {1,2,3}, {12,13,14}, {15,16,17}, {21,22,23}, {25,25} } },
      { name = "三色同顺", tag = "2番 / 副露1番", desc = "三种花色各有一组同数字的顺子；图示 123m・123p・123s。",
        groups = { {1,2,3}, {10,11,12}, {19,20,21}, {4,5,6}, {15,15} } },
      { name = "一气通贯", tag = "2番 / 副露1番", desc = "同一花色凑齐 123・456・789 三组顺子；图示 123m 456m 789m。",
        groups = { {1,2,3}, {4,5,6}, {7,8,9}, {13,14,15}, {23,23} } },
      { name = "混全带幺九", tag = "2番 / 副露1番", desc = "每组面子与将牌都带幺九牌，且含字牌与至少一组顺子；图示含东将牌。",
        groups = { {1,2,3}, {16,17,18}, {19,20,21}, {27,27,27}, {28,28} } },
    },
  },
  {
    title = "二番役 ②",
    items = {
      { name = "七对子", tag = "2番", desc = "门清时七组不同对子；不能有四张同牌拆成两对，图示七对子为 25 符。",
        groups = { {1,1}, {5,5}, {9,9}, {11,11}, {17,17}, {21,21}, {28,28} } },
      { name = "对对和", tag = "2番", desc = "四组面子全部为刻子（或杠），加一组将牌；图示 111m 333p 555s 777s + 99p。",
        groups = { {1,1,1}, {12,12,12}, {23,23,23}, {25,25,25}, {18,18} } },
      { name = "三暗刻", tag = "2番", desc = "三组暗刻（暗杠也算暗刻）加另一组面子与将牌；图示 222m 555p 888s 暗刻。",
        groups = { {2,2,2}, {14,14,14}, {26,26,26}, {7,8,9}, {12,12} } },
      { name = "三杠子", tag = "2番", desc = "一局中自己开出三个杠，2 番；图示东/南/西三暗杠 + 234m + 55s，共 17 张。",
        groups = { {28,28,28,28}, {29,29,29,29}, {30,30,30,30}, {2,3,4}, {23,23} } },
    },
  },
  {
    title = "二番役 ③ / 三番役",
    items = {
      { name = "小三元", tag = "2番", desc = "两组三元牌刻子 + 第三种三元牌将牌，另配一组面子；图示白白白・发发发・中中。",
        groups = { {32,32,32}, {33,33,33}, {34,34}, {1,2,3}, {22,23,24} } },
      { name = "混老头", tag = "2番", desc = "整手牌全部是幺九牌与字牌（七对子或对对形均可）；图示含东将牌。",
        groups = { {1,1,1}, {18,18,18}, {32,32,32}, {33,33,33}, {28,28} } },
      { name = "混一色", tag = "3番 / 副露2番", desc = "只有一种数牌花色加字牌；图示万子 + 白刻子 + 东将牌。",
        groups = { {2,3,4}, {5,6,7}, {7,8,9}, {32,32,32}, {28,28} } },
      { name = "纯全带幺九", tag = "3番 / 副露2番", desc = "每组面子与将牌都带幺九牌，不含字牌，且至少一组顺子；图示 123m・789m・123p・999s + 11p。",
        groups = { {1,2,3}, {7,8,9}, {10,11,12}, {27,27,27}, {10,10} } },
    },
  },
  {
    title = "二杯口 / 六番役与役满 ①",
    items = {
      { name = "二杯口", tag = "3番", desc = "门清时有两组“一杯口”（两组相同顺子各重复一次）；图示 123m×2 + 456p×2 + 77s。",
        groups = { {1,2,3}, {1,2,3}, {13,14,15}, {13,14,15}, {25,25} } },
      { name = "清一色", tag = "6番 / 副露5番", desc = "整手牌只使用一种数牌花色，不含字牌；图示全万子。",
        groups = { {1,2,3}, {4,5,6}, {7,8,9}, {2,3,4}, {5,5} } },
      { name = "天和", tag = "役满", desc = "庄家配牌 14 张即和牌（役满）；图示为配牌即成和牌形状。",
        groups = { {1,2,3}, {4,5,6}, {16,17,18}, {21,22,23}, {26,26} } },
      { name = "地和", tag = "役满", desc = "闲家第一次摸牌即和牌，且此前无人鸣牌（役满）；图示为门清和牌形。",
        groups = { {2,3,4}, {12,13,14}, {15,16,17}, {25,26,27}, {8,8} } },
    },
  },
  {
    title = "役满 ② · 国士与九莲",
    items = {
      { name = "国士无双", tag = "役满", desc = "13 种幺九牌各一张，再有一张重复（图中 1m 对子）；单骑听最后一种幺九牌为单倍。",
        groups = { {1,9,10,18,19,27,28,29,30,31,32,33,34,1} } },
      { name = "国士无双十三面", tag = "双倍役满", desc = "和牌前已有 13 种幺九牌各一张，十三面听任意一种幺九牌；和牌成双倍役满。图示 1m 为和牌张。",
        groups = { {1,9,10,18,19,27,28,29,30,31,32,33,34}, {1} } },
      { name = "九莲宝灯", tag = "役满", desc = "门清清一色中，1112345678999 加任意一张同花色牌；九面听和牌升级为纯正九莲宝灯。图示加 5m。",
        groups = { {1,1,1,2,3,4,5,6,7,8,9,9,9,5} } },
      { name = "纯正九莲宝灯", tag = "双倍役满", desc = "和牌前正好是 1112345678999 的九面听，和任意一张同花色牌成双倍役满；图示 1m 为和牌张。",
        groups = { {1,1,1,2,3,4,5,6,7,8,9,9,9}, {1} } },
    },
  },
  {
    title = "役满 ③ · 四暗刻与四杠子",
    items = {
      { name = "四暗刻", tag = "役满", desc = "四组暗刻 + 将牌；双碰和牌或非单骑自摸为单倍，单骑和牌为双倍。图示 222m・333p・555s・777s + 88s。",
        groups = { {2,2,2}, {12,12,12}, {23,23,23}, {25,25,25}, {26,26} } },
      { name = "四暗刻单骑", tag = "双倍役满", desc = "四组暗刻并以单骑听将牌和牌，成双倍役满；图示四暗刻单骑 88s。",
        groups = { {2,2,2}, {12,12,12}, {23,23,23}, {25,25,25}, {26,26} } },
      { name = "四杠子", tag = "役满", desc = "一局中自己开出四个杠并和牌（役满）；四杠全为同一人所开时才继续手牌。图示东南西北四杠 + 白白，共 18 张。",
        groups = { {28,28,28,28}, {29,29,29,29}, {30,30,30,30}, {31,31,31,31}, {32,32} } },
    },
  },
  {
    title = "役满 ④ · 三元与四喜",
    items = {
      { name = "大三元", tag = "役满", desc = "白、发、中三元牌各一组刻子（役满）；图示白白白・发发发・中中中。",
        groups = { {32,32,32}, {33,33,33}, {34,34,34}, {1,2,3}, {23,23} } },
      { name = "小四喜", tag = "役满", desc = "三种风牌刻子 + 第四种风牌作将牌（役满）；图示东・南・西刻子 + 北北 + 123m。",
        groups = { {28,28,28}, {29,29,29}, {30,30,30}, {31,31}, {1,2,3} } },
      { name = "大四喜", tag = "双倍役满", desc = "东、南、西、北四种风牌各一组刻子；双倍役满，可与其他役满叠加（图示另成字一色）。",
        groups = { {28,28,28}, {29,29,29}, {30,30,30}, {31,31,31}, {32,32} } },
    },
  },
  {
    title = "役满 ⑤ · 字牌与老头",
    items = {
      { name = "字一色", tag = "役满", desc = "整手牌全部由风牌与三元牌组成（役满）；可与其他役满叠加。图示含东南与三元牌。",
        groups = { {28,28,28}, {29,29,29}, {32,32,32}, {33,33,33}, {34,34} } },
      { name = "清老头", tag = "役满", desc = "整手牌全部由数牌 1、9 组成，不含字牌（役满）；图示 111m・999m・111p・999s + 99p。",
        groups = { {1,1,1}, {9,9,9}, {10,10,10}, {27,27,27}, {18,18} } },
      { name = "绿一色", tag = "役满", desc = "只由 2、3、4、6、8 索与发组成的和牌（役满）；可无发。图示 234s・666s・888s + 发发发 + 22s。",
        groups = { {20,21,22}, {24,24,24}, {26,26,26}, {33,33,33}, {20,20} } },
    },
  },
}

-- Count tiles per type and allocate distinct physical ids (copies 0..3) so
-- tile tooltips and red-five rendering behave like real hands.
local function allocateTiles(groups)
  local used, tiles = {}, {}
  for gi = 1, #groups do
    local g = groups[gi]
    for ti = 1, #g do
      local t = g[ti]
      local u = used[t] or 0
      if u >= 4 then return nil, "too many copies of type " .. tostring(t) end
      used[t] = u + 1
      tiles[#tiles + 1] = { group = gi, type = t, id = (t - 1) * 4 + u }
    end
  end
  return tiles
end

local YakuPanel = {}
YakuPanel.__index = YakuPanel

function Yaku.Build(app)
  local root = app.root
  local frame = CreateFrame("Frame", nil, root)
  frame:SetAllPoints(root)
  frame:SetFrameLevel(90)
  frame:EnableMouse(true)
  frame:Hide()
  Theme.Color(frame, "BACKGROUND", 0, 0, 0, 0.82, 0, 0, Theme.WIDTH, Theme.HEIGHT)
  local panel = CreateFrame("Frame", nil, frame)
  panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 52, -34)
  panel:SetSize(920, 636)
  panel:SetFrameLevel(91)
  Theme.Tex(panel, "BACKGROUND", "result_bg.tga", 0, 0, 920, 636)
  Theme.Label(panel, "役种一览", "BOLD", 25, Theme.C.gold, 32, 12, 856, 36, "CENTER", "MIDDLE")
  local subtitle = Theme.Label(panel, "日麻役种与完整牌型示例", "REGULAR", 12, Theme.C.muted, 32, 47, 856, 20, "CENTER", "MIDDLE")
  Theme.Divider(panel, 36, 74, 848, 0.30)

  local self = setmetatable({ app = app, frame = frame, panel = panel, pages = Yaku.PAGES, page = 1 }, YakuPanel)
  self.subtitle = subtitle
  self.rows = {}
  for i = 1, 4 do
    local ry = 84 + (i - 1) * 104
    local bg = Theme.Color(panel, "ARTWORK", 0.94, 0.86, 0.68, 0.055, 20, ry, 880, 98)
    local accent = Theme.Color(panel, "ARTWORK", 0.93, 0.80, 0.52, 0.68, 20, ry, 3, 98)
    local name = Theme.Label(panel, "", "BOLD", 17, Theme.C.gold, 38, ry + 6, 232, 26, "LEFT", "MIDDLE")
    local tag = Theme.Label(panel, "", "BOLD", 12, Theme.C.orange, 270, ry + 8, 106, 22, "RIGHT", "MIDDLE")
    local desc = Theme.Label(panel, "", "REGULAR", 11, Theme.C.cream, 38, ry + 36, 334, 56, "LEFT", "TOP", true)
    self.rows[i] = { bg = bg, accent = accent, name = name, tag = tag, desc = desc }
  end

  self.pool = Widgets.TilePool(panel, 93, 80)
  self.prevBtn = Widgets.Button({ parent = panel, x = 40, y = 520, w = 130, h = 42, text = "上一页", style = "dark", size = 14,
    onClick = function() self:Step(-1) end })
  self.nextBtn = Widgets.Button({ parent = panel, x = 546, y = 520, w = 130, h = 42, text = "下一页", style = "dark", size = 14,
    onClick = function() self:Step(1) end })
  self.closeBtn = Widgets.Button({ parent = panel, x = 750, y = 520, w = 130, h = 42, text = "关闭", style = "gold", size = 14,
    onClick = function() self:Close() end })
  self.prevBtn:SetFrameLevel(94); self.nextBtn:SetFrameLevel(94); self.closeBtn:SetFrameLevel(94)
  self.pageText = Theme.Label(panel, "", "BOLD", 13, Theme.C.gold, 178, 520, 360, 42, "CENTER", "MIDDLE")
  self.note = Theme.Label(panel,
    "番数按门清标准标注，副露降番见各行文字；宝牌 / 赤宝牌 / 里宝牌只加番、不作独立役种。\n" ..
    "示例仅展示完整牌型，可能复合其他役；累计 13 番以上为累计役满（单倍）。双倍役满：大四喜、四暗刻单骑、纯正九莲宝灯、国士无双十三面；多个役满可叠加。",
    "REGULAR", 10, Theme.C.muted, 40, 572, 840, 48, "CENTER", "TOP", true)
  self:Render()
  return self
end

function YakuPanel:Render()
  local page = self.pages[self.page]
  self.subtitle:SetText("日麻役种与完整牌型示例 · 共 " .. tostring(#self.pages) .. " 页")
  self.pageText:SetText("第 " .. tostring(self.page) .. " / " .. tostring(#self.pages) .. " 页 · " .. (page.title or ""))
  self.pool:Begin()
  for i = 1, 4 do
    local row = self.rows[i]
    local it = page.items[i]
    if it then
      row.bg:Show(); row.accent:Show(); row.name:Show(); row.tag:Show(); row.desc:Show()
      row.name:SetText(it.name or "")
      row.tag:SetText(it.tag or "")
      row.desc:SetText(it.desc or "")
      local ry = 84 + (i - 1) * 104
      local tiles = allocateTiles(it.groups or {})
      if tiles then
        local count, ngroups = #tiles, #(it.groups or {})
        local large = count > 15
        local tw = large and 24 or 27
        local th = large and 32 or 36
        local gap = 8
        local total = count * tw + math.max(0, ngroups - 1) * gap
        if total > 496 then gap = 4; total = count * tw + math.max(0, ngroups - 1) * gap end
        local x = 386 + math.floor((496 - total) / 2)
        local y = ry + math.floor((98 - th) / 2)
        local prevGroup = 1
        for ti = 1, count do
          local t = tiles[ti]
          if t.group ~= prevGroup then x = x + gap; prevGroup = t.group end
          self.pool:Add({
            cell = t.type - 1,
            x = x, y = y, w = tw, h = th,
            tipTitle = (TILES[t.type] and TILES[t.type].name) or tostring(t.type),
            tipLines = { "役种完整牌型示例", it.name or "" },
          })
          x = x + tw
        end
      end
    else
      row.bg:Hide(); row.accent:Hide(); row.name:Hide(); row.tag:Hide(); row.desc:Hide()
    end
  end
  self.pool:Finish()
end

function YakuPanel:Open(page)
  self.page = math.max(1, math.min(#self.pages, tonumber(page) or self.page or 1))
  self:Render()
  self.frame:Show()
end

function YakuPanel:Step(delta)
  local n = #self.pages
  self.page = ((self.page - 1 + (tonumber(delta) or 1)) % n) + 1
  self:Render()
  return self.page
end

function YakuPanel:Close() self.frame:Hide() end
function YakuPanel:Hide() self.frame:Hide() end
function YakuPanel:IsShown() return self.frame:IsShown() end

return Yaku
