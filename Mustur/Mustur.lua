local GUILD, DEV = "Managed Expectations", "Geto Pod"
local PREFIX, HOUR, DAY = "Mustur1", 3600, 86400
local floor, max, min = math.floor, math.max, math.min

local roster, ready, settled = {}, false, false
local refresh, toast, openRaids

local function now() return GetServerTime() end
local function say(text) print("|cff7fd4ffMustur|r " .. text) end
local function later(seconds, fn) C_Timer.After(seconds, fn) end
local function hidden(value) return issecretvalue ~= nil and issecretvalue(value) end

local frame, handlers = CreateFrame("Frame"), {}
local function on(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    if event:find("_") then frame:RegisterEvent(event) end
  end
  table.insert(handlers[event], fn)
end
local function tell(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do
    fn(...)
  end
end
frame:SetScript("OnEvent", function(_, ...) tell(...) end)

local CLASSES = { "WARRIOR", "PALADIN", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE", "WARLOCK", "HUNTER" }
local CLASS_NUMBER = tInvert(CLASSES)
local ROLES = { "T", "H", "M", "R" }
local ROLE = { T = "Tank", H = "Healer", M = "Melee", R = "Ranged" }
local ANSWERS = { "in", "late", "maybe", "bench", "out", "none" }
local ANSWER = { ["in"] = "I'm in", late = "Late", maybe = "Maybe", bench = "Bench", out = "Can't", none = "No answer" }
local ROLE_ICON = { T = "shield", H = "cross", M = "sword", R = "target" }
local ANSWER_ICON = { ["in"] = "check", late = "clock", maybe = "question", bench = "pause", out = "x", none = "dots" }
local SPECS = {
  [11] = { "Protection", "T", "Protection", "INV_Shield_06" },
  [12] = { "Fury", "M", "Fury", "Ability_Warrior_InnerRage" },
  [13] = { "Arms", "M", "Arms", "Ability_Rogue_Eviscerate" },
  [21] = { "Holy", "H", "Holy1", "Spell_Holy_HolyBolt" },
  [22] = { "Protection", "T", "Protection1", "Spell_Holy_DevotionAura" },
  [23] = { "Retribution", "M", "Retribution", "Spell_Holy_AuraOfLight" },
  [24] = { "Shockadin", "M", "Shockadin", "Spell_Holy_SearingLight" },
  [31] = { "Holy", "H", "Holy", "Spell_Holy_HolyBolt" },
  [32] = { "Discipline", "H", "Discipline", "Spell_Holy_WordFortitude" },
  [33] = { "Shadow", "R", "Shadow", "Spell_Shadow_ShadowWordPain" },
  [34] = { "Smite", "R", "Smite", "Spell_Holy_HolySmite" },
  [41] = { "Restoration", "H", "Restoration1", "Spell_Nature_MagicImmunity" },
  [42] = { "Enhancement", "M", "Enhancement", "Spell_Nature_LightningShield" },
  [43] = { "Elemental", "R", "Elemental", "Spell_Nature_Lightning" },
  [51] = { "Restoration", "H", "Restoration", "Spell_Nature_HealingTouch" },
  [52] = { "Bear", "T", "Guardian", "Ability_Racial_BearForm" },
  [53] = { "Cat", "M", "Feral", "Ability_Druid_CatForm" },
  [54] = { "Balance", "R", "Balance", "Spell_Nature_StarFall" },
  [61] = { "Combat", "M", "Combat", "Ability_BackStab" },
  [62] = { "Assassination", "M", "Assassination", "Ability_Rogue_Eviscerate" },
  [63] = { "Subtlety", "M", "Subtlety", "Ability_Stealth" },
  [71] = { "Frost", "R", "Frost", "Spell_Frost_FrostBolt02" },
  [72] = { "Fire", "R", "Fire", "Spell_Fire_FireBolt02" },
  [73] = { "Arcane", "R", "Arcane", "Spell_Holy_MagicalSentry" },
  [81] = { "Destruction", "R", "Destruction", "Spell_Shadow_RainOfFire" },
  [82] = { "Affliction", "R", "Affliction", "Spell_Shadow_DeathCoil" },
  [83] = { "Demonology", "R", "Demonology", "Spell_Shadow_Metamorphosis" },
  [91] = { "Marksmanship", "R", "Marksmanship", "Ability_Marksmanship" },
  [92] = { "Beast Mastery", "R", "Beastmastery", "Ability_Hunter_BeastTaming" },
  [93] = { "Survival", "M", "Survival", "Ability_Hunter_SwiftStrike" },
}

local function specsOf(class)
  local list = {}
  for i = 1, 4 do
    if SPECS[class * 10 + i] then table.insert(list, class * 10 + i) end
  end
  return list
end
local function specName(spec) return SPECS[spec] and SPECS[spec][1] or "" end
local function roleOf(spec) return SPECS[spec] and SPECS[spec][2] or "M" end
local function specIcon(spec) return "Interface\\Icons\\" .. (SPECS[spec] and SPECS[spec][4] or "INV_Misc_QuestionMark") end

local function nameOf(text)
  if type(text) ~= "string" or hidden(text) then return end
  if text:find("^[^%-]+ [^%-]") then
    text = text:match("^[^%-]+")
  else
    local first, last = text:match("^([^%-]+)%-([^%-]+)")
    text = first and first .. " " .. last or text:gsub("%-+$", "")
  end
  text = strtrim(text:gsub("%s+", " "), " ")
  return text ~= "" and text or nil
end
local function nameOfUnit(unit)
  local first, last = UnitName(unit)
  if not first or hidden(first) then return end
  return nameOf(last and not hidden(last) and last ~= "" and first .. " " .. last or first)
end
local me
local function myName()
  me = me or nameOfUnit("player")
  return me
end
local function myClass() return CLASS_NUMBER[select(2, UnitClass("player"))] end

local function guildName()
  local name = GetGuildInfo("player")
  return name and not hidden(name) and name ~= "" and name or nil
end
local function db()
  local guilds, key = MusturDB.guilds, guildName() or ""
  guilds[key] = guilds[key] or { events = {}, last = {} }
  guilds[key].linked = guilds[key].linked or {}
  guilds[key].lines = guilds[key].lines or {}
  return guilds[key]
end

local function readRoster()
  local count = GetNumGuildMembers()
  if not IsInGuild() or count == 0 then return end
  roster = {}
  for i = 1, count do
    local full, title, rank, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
    local name = nameOf(full)
    if name then
      local years, months, days = 0, 0, 0
      if not online then
        years, months, days = GetGuildRosterLastOnline(i)
      end
      roster[name] = {
        full = full,
        class = class,
        level = level,
        online = online,
        away = (years or 0) * 365 + (months or 0) * 30 + (days or 0),
        officer = rank <= 1 or title:lower():find("officer") ~= nil or (name == DEV and guildName() == GUILD),
      }
    end
  end
  if not ready then
    ready = true
    tell("ready")
  end
  tell("change")
end
on("GUILD_ROSTER_UPDATE", readRoster)

local function isOfficer(name) return roster[name] ~= nil and roster[name].officer end
local function canLead() return isOfficer(myName()) end
local function classOf(name, answer)
  local spec = answer and answer.sp or db().last[name]
  return spec and floor(spec / 10) or roster[name] and CLASS_NUMBER[roster[name].class]
end
local function colored(name, answer)
  local color = RAID_CLASS_COLORS[CLASSES[classOf(name, answer)]]
  return color and color:WrapTextInColorCode(name) or name
end

local function tidyDate(text) return (text:gsub(" 0(%d)", " %1"):gsub("^0", "")) end
local function clock(t) return (tidyDate(date("%I:%M %p", t)):gsub(":00", "")) end
local function dayAndTime(t) return tidyDate(date("%A, %b %d", t)) .. ", " .. clock(t) end
local function serverTime(t) return t + floor((C_DateAndTime.GetServerTimeLocal() - now()) / 900 + 0.5) * 900 end
local function serverDate(t) return date("!*t", serverTime(t)) end
local function countdown(t)
  local left = t - now()
  if left < 0 then return "now" end
  if left < HOUR then return "in " .. max(1, floor(left / 60)) .. " min" end
  if left < 2 * DAY then return "in " .. floor(left / HOUR + 0.5) .. " h" end
  return "in " .. floor(left / DAY + 0.5) .. " days"
end
local function dayName(t)
  local a, b = date("*t", now()), date("*t", t)
  local noon = function(d) return time({ year = d.year, month = d.month, day = d.day, hour = 12 }) end
  local days = floor((noon(b) - noon(a)) / DAY + 0.5)
  return days == 0 and "Today" or days == 1 and "Tomorrow" or days > 1 and days < 7 and date("%A", t) or tidyDate(date("%a, %b %d", t))
end

local LETTERS = "abcdefghjkmnpqrstuvwxyz23456789"
local function hash(text)
  local h, id = 5381, ""
  for i = 1, #text do
    h = (h * 33 + text:byte(i)) % 4294967296
  end
  for _ = 1, 5 do
    id = id .. LETTERS:sub(h % #LETTERS + 1, h % #LETTERS + 1)
    h = floor(h / #LETTERS)
  end
  return id
end

local function isComing(answer) return answer and (answer.st == "in" or answer.st == "late") end
local function getRaid(id)
  local raid = db().events[id]
  return raid and not raid.del and raid or nil
end
local function listRaids(past)
  local list = {}
  for _, raid in pairs(db().events) do
    if not raid.del and (past or raid.t + 4 * HOUR > now()) then table.insert(list, raid) end
  end
  table.sort(list, function(a, b) return a.t < b.t or a.t == b.t and a.id < b.id end)
  return list
end
local function sortRaid(raid)
  local board = { T = {}, H = {}, M = {}, R = {}, wait = {}, maybe = {}, bench = {}, out = {}, count = 0 }
  local coming = {}
  for name, answer in pairs(raid.su) do
    local entry = { name = name, answer = answer }
    if isComing(answer) then
      table.insert(coming, entry)
    elseif board[answer.st] then
      table.insert(board[answer.st], entry)
    end
  end
  local byName = function(a, b) return a.name < b.name end
  for _, st in ipairs({ "maybe", "bench", "out" }) do
    table.sort(board[st], byName)
  end
  table.sort(coming, function(a, b) return a.answer.o < b.answer.o or a.answer.o == b.answer.o and byName(a, b) end)
  for i, entry in ipairs(coming) do
    table.insert(i > raid.size and board.wait or board[roleOf(entry.answer.sp)], entry)
  end
  board.count = min(#coming, raid.size)
  return board
end
local function silentMembers(raid)
  local list = {}
  for name, member in pairs(roster) do
    local answer = raid.su[name]
    if (not answer or answer.st == "none") and member.level >= 55 and member.away <= 14 then table.insert(list, name) end
  end
  table.sort(list)
  return list
end

local function saveRaid(raid, changes)
  local before = db().events[raid.id] and { t = raid.t, title = raid.title, note = raid.note }
  for key, value in pairs(changes) do
    raid[key] = value
  end
  raid.v = max(now(), (raid.v or 0) + 1)
  db().events[raid.id] = raid
  tell("raid", raid, true, before)
end
local function newRaid(fields)
  local raid = { id = hash(myName() .. now() .. fields.title), by = myName(), su = {}, gr = {}, gv = 0 }
  saveRaid(raid, fields)
  return raid
end
local function setAnswer(raid, name, st, spec, by)
  local old = raid.su[name]
  local class = classOf(name, old)
  local t = max(now(), old and old.t + 1 or 0)
  local answer = { st = st, sp = spec or old and old.sp or db().last[name] or class and class * 10 + 1, t = t, by = by or name }
  if isComing(answer) then
    answer.o = isComing(old) and old.o or t
  else
    raid.gr[name] = nil
  end
  raid.su[name] = answer
  db().last[name] = answer.sp
  tell("answer", raid, name, answer, true)
end
local function setGroups(raid, groups)
  raid.gr, raid.gv = groups, max(now(), raid.gv + 1)
  tell("groups", raid, true)
end

local function repeatWeekly()
  local raids = db().events
  for id, raid in pairs(raids) do
    if (raid.del and raid.v or raid.t) < now() - 7 * DAY then raids[id] = nil end
  end
  if not canLead() then return end
  for _, raid in ipairs(listRaids(true)) do
    if raid.rep and raid.t + 4 * HOUR < now() then
      local d = date("*t", raid.t)
      repeat
        d.day, d.isdst = d.day + 7, nil
        d = date("*t", time(d))
      until time(d) >= now()
      local t = time(d)
      local id = hash(raid.id .. floor(t / DAY))
      raid.rep = nil
      if not raids[id] then
        raids[id] = {
          id = id,
          v = raid.t,
          by = raid.by,
          title = raid.title,
          t = t,
          size = raid.size,
          tanks = raid.tanks,
          heals = raid.heals,
          note = raid.note,
          rep = true,
          su = {},
          gr = {},
          gv = 0,
        }
        tell("raid", raids[id], true)
      end
    end
  end
end

local function clean(value) return (tostring(value == nil and "" or value):gsub("[\t\n\r|~;]", " ")) end

local sendAll, hello, fresh
do
  local queue, tokens, filled, pumping = {}, 8, 0, false
  local function pump()
    pumping = false
    tokens = min(8, tokens + GetTime() - filled)
    filled = GetTime()
    local locked = C_ChatInfo.InChatMessagingLockdown()
    while queue[1] and tokens >= 1 and not locked do
      if C_ChatInfo.SendAddonMessage(PREFIX, queue[1], "GUILD") ~= 0 then
        tokens = 0
        break
      end
      tokens = tokens - 1
      table.remove(queue, 1)
    end
    if queue[1] then
      pumping = true
      later(locked and 5 or 1.1, pump)
    end
  end
  local serial = 0
  local function send(...)
    if not guildName() then return end
    local message = table.concat({ ... }, "\t")
    local parts = math.ceil(#message / 230)
    serial = serial % 999 + 1
    for i = 1, parts do
      table.insert(queue, serial .. "," .. i .. "," .. parts .. "," .. message:sub(i * 230 - 229, i * 230))
    end
    if not pumping then pump() end
  end

  local heard = {}
  function fresh(key, seconds)
    if heard[key] and GetTime() - heard[key] < seconds then return false end
    heard[key] = GetTime()
    return true
  end

  local function mark(raid)
    if raid.del then return "x" end
    local count, newest = 0, 0
    for _, answer in pairs(raid.su) do
      count, newest = count + 1, max(newest, answer.t)
    end
    return table.concat({ raid.v, raid.gv, count, newest }, ".")
  end
  local function sendRaid(raid)
    send(
      "raid",
      raid.id,
      raid.v,
      clean(raid.by),
      clean(raid.title),
      raid.t,
      raid.size,
      raid.tanks,
      raid.heals,
      clean(raid.note),
      raid.closed and 1 or "",
      raid.del and 1 or "",
      raid.rep and 1 or ""
    )
  end
  local function answerLine(name, answer)
    return table.concat({ clean(name), answer.st, answer.sp or "", answer.t, answer.o or "", clean(answer.by), "" }, "~")
  end
  local function sendAnswers(raid)
    local lines = {}
    for name, answer in pairs(raid.su) do
      table.insert(lines, answerLine(name, answer))
    end
    if lines[1] then send("answers", raid.id, table.concat(lines, ";")) end
  end
  local function sendGroups(raid)
    local lines = {}
    for name, group in pairs(raid.gr) do
      table.insert(lines, clean(name) .. "~" .. group)
    end
    if raid.gv > 0 then send("groups", raid.id, raid.gv, table.concat(lines, ";")) end
  end
  function sendAll(raid)
    sendRaid(raid)
    if raid.del then return end
    sendAnswers(raid)
    sendGroups(raid)
  end
  on("raid", function(raid, mine)
    if mine then sendRaid(raid) end
  end)
  on("answer", function(raid, name, answer, mine)
    if mine then send("answers", raid.id, answerLine(name, answer)) end
  end)
  on("groups", function(raid, mine)
    if mine then sendGroups(raid) end
  end)

  function hello(first)
    local marks = {}
    for id, raid in pairs(db().events) do
      table.insert(marks, id .. "=" .. mark(raid))
    end
    send("hello", table.concat(marks, ";"), first and 1 or "", MusturDB.linked and "linked" or "no")
  end

  local take = {}
  function take.hello(from, list, first, linked)
    if linked == "linked" and roster[from] then tell("linked", from) end
    local theirs, lacking = {}, false
    for id, text in list:gmatch("(%w+)=([^;]+)") do
      theirs[id] = text
      local raid = db().events[id]
      if text == "x" then
        lacking = lacking or raid ~= nil and not raid.del
      else
        lacking = lacking or not raid or not raid.del and mark(raid) ~= text
      end
    end
    local delay = (canLead() and 0.5 or 2.5) + math.random() * 2
    for id, raid in pairs(db().events) do
      if theirs[id] ~= mark(raid) and (theirs[id] or not raid.del) then
        later(delay, function()
          if fresh(id .. mark(raid), 15) then sendAll(raid) end
        end)
      end
    end
    if lacking and first == "1" then later(3 + math.random() * 3, hello) end
  end
  function take.raid(from, id, v, by, title, t, size, tanks, heals, note, closed, del, rep)
    local old = db().events[id]
    v, t = tonumber(v), tonumber(t)
    if old and old.v >= v or v > now() + 300 or (old or del == "1") and not isOfficer(from) then return end
    local raid = old or { id = id, su = {}, gr = {}, gv = 0 }
    local before = old and { t = old.t, title = old.title, del = old.del }
    raid.v, raid.by, raid.title, raid.t, raid.size, raid.tanks, raid.heals, raid.note = v, by, title, t, tonumber(size), tonumber(tanks), tonumber(heals), note
    raid.closed, raid.del, raid.rep = closed == "1" or nil, del == "1" or nil, rep == "1" or nil
    db().events[id] = raid
    fresh(id .. mark(raid), 15)
    tell("raid", raid, false, before)
  end
  function take.answers(from, id, list)
    local raid = db().events[id]
    if not raid or raid.del then return end
    for line in list:gmatch("[^;]+") do
      local name, st, spec, t, first, by = line:match("^([^~]*)~([^~]*)~([^~]*)~([^~]*)~([^~]*)~([^~]*)~")
      t = tonumber(t)
      local old = raid.su[name]
      if ANSWER[st] and name:sub(1, 1) ~= "@" and t <= now() + 300 and (not old or t > old.t) then
        local answer = { st = st, sp = tonumber(spec), t = t, o = tonumber(first) or isComing({ st = st }) and t or nil, by = by }
        raid.su[name] = answer
        if answer.sp then db().last[name] = answer.sp end
        tell("answer", raid, name, answer, false)
      end
    end
    fresh(id .. mark(raid), 15)
  end
  function take.groups(from, id, v, list)
    local raid = db().events[id]
    v = tonumber(v)
    if not raid or v <= raid.gv or v > now() + 300 or raid.gv > 0 and not isOfficer(from) then return end
    raid.gv, raid.gr = v, {}
    for name, group in list:gmatch("([^;~]+)~(%d)") do
      raid.gr[name] = tonumber(group)
    end
    fresh(id .. mark(raid), 15)
    tell("groups", raid, false)
  end

  local parts, early = {}, {}
  local function receive(from, message)
    local fields = { strsplit("\t", message) }
    local handler = take[fields[1]]
    if handler then handler(from, unpack(fields, 2)) end
  end
  on("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX or hidden(text) then return end
    local from = nameOf(sender)
    local id, i, count, body = text:match("^(%d+),(%d+),(%d+),(.*)$")
    if not id or from == myName() or channel == "WHISPER" then return end
    local key = from .. id
    local part = parts[key]
    if not part or part.count ~= count then part = { count = count, got = 0 } end
    parts[key] = part
    if not part[tonumber(i)] then part.got = part.got + 1 end
    part[tonumber(i)] = body
    if part.got < tonumber(count) then return end
    parts[key] = nil
    local message = table.concat(part)
    if ready then
      receive(from, message)
    else
      table.insert(early, { from, message })
    end
  end)
  on("ready", function()
    for _, item in ipairs(early) do
      receive(item[1], item[2])
    end
    early = {}
  end)
end

local chatLine, isLine, isLinked
do
  local SAY = { ["in"] = "is in for", late = "will be late for", maybe = "is a maybe for", bench = "is on the bench for", out = "can't make", none = "took back their answer for" }
  local sentAt, sender = 0, nil
  function isLine(text)
    return not hidden(text) and (text:find("Mustur: .+ on %a+, %a+ %d+ at [%d:]+ [AP]M") or text:find("Mustur: .+ linked Discord %(server time [%d:]+ [AP]M%)$")) ~= nil
  end
  local function serverClock(t, format) return (tidyDate(date("!" .. format, serverTime(t))):gsub(":00", "")) end
  local function called(raid) return clean(raid.title):sub(1, 60) .. " on " .. serverClock(raid.t, "%a, %b %d at %I:%M %p") end
  function chatLine(line)
    local raid, from = db().events[line.id], line.from
    if not line.id then return "Mustur: " .. myName() .. " linked Discord (server time " .. serverClock(now(), "%I:%M %p") .. ")" end
    if not raid then return end
    if line.name then
      local answer = raid.su[line.name]
      local spec = isComing(answer) and SPECS[answer.sp]
      local class = spec and CLASSES[floor(answer.sp / 10)]
      return "Mustur: " .. line.name .. " " .. SAY[answer.st] .. " " .. called(raid) .. (spec and " (" .. spec[1] .. " " .. class:sub(1, 1) .. class:sub(2):lower() .. ")" or "")
    end
    local function fit(text) return text:sub(1, 255):match("^(.-)%s*$") end
    local note = clean(raid.note):match("^%s*(.-)%s*$")
    local text = "Mustur: " .. (from and myName() or raid.by) .. " "
    if raid.del then return text .. "called off " .. called(from) end
    if from and from.title == raid.title and from.t == raid.t then return fit(text .. (note == "" and "removed" or "changed") .. " the note for " .. called(raid) .. (note ~= "" and ": " .. note or "")) end
    text = text .. (from and "changed " .. called(from) .. " to " or "planned ") .. called(raid)
    return fit(text .. (note ~= "" and " - " .. note or ""))
  end
  function isLinked(name) return db().linked[name] or name == myName() and MusturDB.linked or false end
  local function link(name)
    if db().linked[name] then return end
    db().linked[name] = true
    tell("change")
  end
  local function press()
    local lines = db().lines
    local line = lines[1]
    if not line or GetTime() < sentAt or GetCurrentKeyBoardFocus() or C_ChatInfo.InChatMessagingLockdown() then return end
    line.text, line.tries = chatLine(line), (line.tries or 0) + 1
    if not line.text or line.tries == 3 then table.remove(lines, 1) end
    if not line.text then return end
    sentAt = GetTime() + 10
    C_ChatInfo.SendChatMessage(line.text, "GUILD")
  end
  local function listen()
    if sender or not db().lines[1] then return end
    sender = CreateFrame("Frame")
    sender:SetScript("OnKeyDown", press)
    sender:EnableKeyboard(true)
    sender:SetPropagateKeyboardInput(true)
  end
  local function queue(line)
    if not MusturDB.linked then return end
    local lines = db().lines
    for i = #lines, 1, -1 do
      if lines[i].id == line.id and lines[i].name == line.name then
        local old = table.remove(lines, i)
        line.from = old.from
        if not old.from and line.off then return end
      end
    end
    table.insert(lines, line)
    listen()
  end
  local function introduce()
    if not MusturDB.linked or db().linked[myName()] then return end
    link(myName())
    queue({})
  end
  local seen, waiting = {}, false
  local function isSeen(text, _, _, _, club, _, id, member)
    if isLine(text) then return true end
    if not id or hidden(id.epoch) then return false end
    local info = C_Club.GetMemberInfo(club, member)
    for _, line in ipairs(seen) do
      if math.abs(id.epoch / 1000000 - line.t) <= 2 and info and info.guid == line.guid then return true end
    end
    return false
  end
  local function tidy()
    if waiting or not CommunitiesFrame then return end
    waiting = true
    C_Timer.After(0, function()
      waiting = false
      CommunitiesFrame.Chat.MessageFrame:RemoveMessagesByPredicate(isSeen)
    end)
  end
  on("window", function()
    hooksecurefunc(CommunitiesFrame.Chat, "AddMessage", tidy)
    tidy()
  end)
  local function heard(text, ...)
    local lines, info, guid = db().lines, select(17, ...), (select(11, ...))
    if isLine(text) then
      table.insert(seen, { t = GetServerTime(), guid = guid })
      tidy()
    elseif not hidden(guid) and guid == UnitGUID("player") then
      sentAt = max(sentAt, GetTime() + 3)
    end
    for i = #lines, 1, -1 do
      if not hidden(text) and (text == lines[i].text or text == chatLine(lines[i])) then
        table.remove(lines, i)
        sentAt = GetTime() + 1.5
      end
    end
    if MusturDB.linked or type(info) ~= "table" or not info.fromDiscord or hidden(info.lastOnlineGUID) or info.lastOnlineGUID ~= UnitGUID("player") then return end
    MusturDB.linked = true
    hello()
    introduce()
    toast({ st = "in", title = "Discord is linked", text = "You can sign up for raids now" })
  end
  on("CHAT_MSG_GUILD", heard)
  on("CHAT_MSG_GUILD_DISCORD", heard)
  on("linked", link)
  on("ready", function()
    introduce()
    listen()
  end)
  on("raid", function(raid, mine, from)
    local same = from and not raid.del and from.t == raid.t and from.title == raid.title and from.note == raid.note
    if mine and not same and raid.t > now() then queue({ id = raid.id, from = from, off = raid.del }) end
  end)
  on("answer", function(raid, name, _, mine)
    if mine and raid.t > now() then queue({ id = raid.id, name = name }) end
  end)
  on("PLAYER_LOGIN", function()
    for _, event in ipairs({ "CHAT_MSG_GUILD", "CHAT_MSG_GUILD_DISCORD" }) do
      ChatFrameUtil.AddMessageEventFilter(event, function(_, _, text) return isLine(text) end)
    end
  end)
end

local toInvite = {}
local function raidMembers()
  local members = {}
  for i = 1, GetNumGroupMembers() do
    local full, _, group = GetRaidRosterInfo(i)
    local name = nameOf(full)
    if name then members[name] = { index = i, group = group } end
  end
  return members
end
local function mayInvite() return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") end
local function inviteMore()
  if not next(toInvite) or InCombatLockdown() then return end
  local members = raidMembers()
  if GetNumGroupMembers() > 1 and not IsInRaid() then
    if mayInvite() then C_PartyInfo.ConvertToRaid() end
    return later(1, inviteMore)
  end
  local sent = 0
  for name, state in pairs(toInvite) do
    if members[name] then
      toInvite[name] = nil
    elseif state == "waiting" and sent < (IsInRaid() and 10 or 4) then
      C_PartyInfo.InviteUnit(name)
      toInvite[name], sent = "sent", sent + 1
    end
  end
  if sent > 0 and IsInRaid() then later(1.5, inviteMore) end
end
local inviting
local function showInvites()
  if not inviting then return end
  local members, there, missing = raidMembers(), 0, {}
  for name, answer in pairs(inviting.su) do
    if isComing(answer) then
      if members[name] or name == myName() then
        there = there + 1
      else
        table.insert(missing, name)
      end
    end
  end
  local done = #missing == 0
  toast({
    key = "invites",
    st = done and "in" or "maybe",
    title = there .. " of " .. there + #missing .. " are in the raid",
    text = done and inviting.title or #missing <= 3 and table.concat(missing, ", ") or #missing .. " still to come",
    stay = 30,
    raid = inviting,
  })
  if done then inviting = nil end
end
local function inviteAll(raid)
  if InCombatLockdown() then return say("Not in a fight.") end
  if IsInGroup() and not mayInvite() then return say("Only the raid leader or an assistant can invite.") end
  local members, offline = raidMembers(), {}
  toInvite, inviting = {}, raid
  local board = sortRaid(raid)
  for _, role in ipairs(ROLES) do
    for _, entry in ipairs(board[role]) do
      local member = roster[entry.name]
      if member and entry.name ~= myName() and not members[entry.name] then
        if member.online then
          toInvite[entry.name] = "waiting"
        else
          table.insert(offline, entry.name)
        end
      end
    end
  end
  if offline[1] then say("Offline: " .. table.concat(offline, ", ")) end
  inviteMore()
  showInvites()
end
on("GROUP_ROSTER_UPDATE", function()
  later(0.5, inviteMore)
  showInvites()
  tell("change")
end)

local function applyGroups(raid, steps)
  steps = steps or 0
  if not IsInRaid() or not mayInvite() or InCombatLockdown() or steps > 80 then return end
  local members, size = raidMembers(), {}
  for i = 1, 8 do
    size[i] = 0
  end
  for _, member in pairs(members) do
    size[member.group] = size[member.group] + 1
  end
  for name, member in pairs(members) do
    local want = raid.gr[name]
    if want and want ~= member.group then
      if size[want] < 5 then
        SetRaidSubgroup(member.index, want)
      else
        for other, place in pairs(members) do
          if place.group == want and raid.gr[other] ~= want then
            SwapRaidSubgroup(member.index, place.index)
            break
          end
        end
      end
      return later(0.4, function() applyGroups(raid, steps + 1) end)
    end
  end
end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local INK, SOFT, FAINT = { 0.93, 0.92, 0.9 }, { 0.66, 0.67, 0.7 }, { 0.45, 0.46, 0.5 }
local GREEN, YELLOW, RED = { 0.36, 0.78, 0.5 }, { 0.95, 0.74, 0.32 }, { 0.88, 0.38, 0.32 }
local TONE = { ["in"] = GREEN, late = GREEN, maybe = YELLOW, bench = YELLOW, out = RED }

local ICONS = tInvert({
  "check",
  "clock",
  "question",
  "x",
  "plus",
  "pencil",
  "grid",
  "invite",
  "refresh",
  "lock",
  "trash",
  "weekly",
  "pause",
  "dots",
  "shield",
  "cross",
  "sword",
  "target",
  "people",
  "down",
})

local function toneOf(answer) return answer and TONE[answer.st] or FAINT end
local function skin(f, alpha)
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  f:SetBackdropColor(0.05, 0.05, 0.06, alpha or 1)
  f:SetBackdropBorderColor(1, 1, 1, 0.16)
end
local function label(parent, color, font)
  local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  text:SetTextColor(unpack(color or INK))
  text:SetJustifyH("LEFT")
  text:SetWordWrap(false)
  return text
end
local function fill(parent, layer, alpha)
  local texture = parent:CreateTexture(nil, layer)
  texture:SetColorTexture(1, 1, 1, alpha)
  return texture
end
local function setIcon(texture, name, color)
  local i = ICONS[name] - 1
  local x, y = i % 8, floor(i / 8)
  texture:SetTexture("Interface\\AddOns\\Mustur\\Icons")
  texture:SetTexCoord(x / 8, (x + 1) / 8, y / 4, (y + 1) / 4)
  texture:SetVertexColor(unpack(color or INK))
end
local function setSpec(texture, spec)
  texture:SetTexture(specIcon(spec))
  texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end
local function image(parent, name, size, color)
  local texture = parent:CreateTexture(nil, "ARTWORK")
  texture:SetSize(size, size)
  if name then setIcon(texture, name, color) end
  return texture
end
local function tooltip(f, text)
  f:HookScript("OnEnter", function()
    local title, line = text, nil
    if type(text) == "function" then
      title, line = text()
    end
    if not title then return end
    GameTooltip:SetOwner(f, "ANCHOR_TOP")
    GameTooltip:SetText(title, 1, 1, 1)
    if line then GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  f:HookScript("OnLeave", GameTooltip_Hide)
end
local function button(parent, name, size, tip, click)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.image = image(b, name, size)
  b.image:SetPoint("CENTER")
  fill(b, "HIGHLIGHT", 0.2):SetAllPoints()
  b:SetScript("OnClick", function() click(b) end)
  if tip then tooltip(b, tip) end
  function b:Activate(active, color)
    b.active = active
    b.image:SetVertexColor(unpack(active and (color or GREEN) or FAINT))
  end
  return b
end
local function textButton(parent, width, click)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  skin(b, 0.8)
  b:SetSize(width, 24)
  b.text = label(b)
  b.text:SetPoint("LEFT", 8, 0)
  fill(b, "HIGHLIGHT", 0.1):SetAllPoints()
  b:SetScript("OnClick", function() click(b) end)
  return b
end
local function input(parent, width, tip)
  local f = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
  skin(f, 0.8)
  f:SetSize(width, 24)
  f:SetFontObject("GameFontHighlightSmall")
  f:SetTextInsets(6, 6, 0, 0)
  f:SetAutoFocus(false)
  f:SetScript("OnEscapePressed", f.ClearFocus)
  f:SetScript("OnEnterPressed", f.ClearFocus)
  if tip then tooltip(f, tip) end
  return f
end
local function window(name, width, height, title)
  local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  skin(f)
  f:SetSize(width, height)
  f:SetPoint("CENTER", 0, 80)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = label(f, INK, "GameFontHighlight")
  f.title:SetPoint("TOPLEFT", 14, -12)
  f.title:SetText(title)
  CreateFrame("Button", nil, f, "UIPanelCloseButtonNoScripts"):SetPoint("TOPRIGHT")
  select(1, f:GetChildren()):SetScript("OnClick", function() f:Hide() end)
  table.insert(UISpecialFrames, name)
  f:Hide()
  return f
end
local function pool(make)
  local p = { used = 0 }
  function p:Reset()
    p.used = 0
    for _, f in ipairs(p) do
      f:Hide()
    end
  end
  function p:Get()
    p.used = p.used + 1
    p[p.used] = p[p.used] or make()
    p[p.used]:Show()
    p[p.used]:ClearAllPoints()
    return p[p.used]
  end
  return p
end
local function scroller(parent)
  local s = CreateFrame("ScrollFrame", nil, parent)
  s.child = CreateFrame("Frame", nil, s)
  s.child:SetSize(10, 10)
  s:SetScrollChild(s.child)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, delta) s:SetVerticalScroll(max(0, min(max(0, s.child:GetHeight() - s:GetHeight()), s:GetVerticalScroll() - delta * 48))) end)
  function s:Fit(height)
    s.child:SetSize(s:GetWidth(), max(10, height))
    if height <= s:GetHeight() then s:SetVerticalScroll(0) end
  end
  return s
end

local menu
local function showMenu(items, anchor)
  if not menu then
    menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    skin(menu)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu.away = CreateFrame("Button", nil, UIParent)
    menu.away:SetAllPoints(UIParent)
    menu.away:SetFrameStrata("FULLSCREEN")
    menu.away:RegisterForClicks("AnyDown")
    menu.away:SetScript("OnClick", function() menu:Hide() end)
    menu:SetScript("OnHide", function() menu.away:Hide() end)
    menu.rows = pool(function()
      local row = CreateFrame("Button", nil, menu)
      row:SetSize(186, 20)
      row.text = label(row)
      row.text:SetPoint("LEFT", 9, 0)
      fill(row, "HIGHLIGHT", 0.1):SetAllPoints()
      return row
    end)
  end
  menu.rows:Reset()
  for i, item in ipairs(items) do
    local row = menu.rows:Get()
    row:SetPoint("TOPLEFT", 4, 15 - i * 20)
    row.text:SetText(item[1])
    row:SetScript("OnClick", function()
      menu:Hide()
      item[2]()
    end)
  end
  menu:SetSize(194, #items * 20 + 10)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  menu.away:Show()
  menu:Show()
end

local showLink
local function mySpec(raid)
  local answer = raid.su[myName()]
  return answer and answer.sp or db().last[myName()] or myClass() * 10 + 1
end
local function answerRaid(raid, st, spec)
  local old = raid.su[myName()]
  if not isLinked(myName()) then return showLink() end
  if isComing({ st = st }) and not isComing(old) then
    if raid.closed then return say("Signups are closed. Ask " .. raid.by .. ".") end
    for name in pairs(MusturDB.mine) do
      if name ~= myName() and isComing(raid.su[name]) then return say("You're already in with " .. name .. ".") end
    end
  end
  setAnswer(raid, myName(), st, spec or mySpec(raid))
end
local function nextOf(list, value)
  for i, item in ipairs(list) do
    if item == value then return list[i % #list + 1] end
  end
  return list[1]
end
local function answerBar(parent, get, done)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(150, 22)
  local buttons = {}
  for i, st in ipairs({ "in", "late", "maybe", "out" }) do
    buttons[st] = button(bar, ANSWER_ICON[st], 18, ANSWER[st], function()
      answerRaid(get(), st)
      if done then done() end
    end)
    buttons[st]:SetPoint("LEFT", i * 28 - 28, 0)
  end
  local spec = button(bar, nil, 20, function() return specName(mySpec(get())) end, function()
    local raid = get()
    local chosen, answer = nextOf(specsOf(myClass()), mySpec(raid)), raid.su[myName()]
    db().last[myName()] = chosen
    if answer then setAnswer(raid, myName(), answer.st, chosen) end
    refresh()
    bar:Paint()
  end)
  spec:SetPoint("LEFT", 122, 0)
  function bar:Paint()
    local raid = get()
    if not raid then return end
    local answer = raid.su[myName()]
    for st, b in pairs(buttons) do
      b:Activate(answer ~= nil and answer.st == st, TONE[st])
    end
    setSpec(spec.image, mySpec(raid))
  end
  return bar
end

local function steps(name, title, lines, copy)
  local f = window(name, 380, 74 + #lines * 22, title)
  for i, line in ipairs(lines) do
    local text = label(f, SOFT)
    text:SetPoint("TOPLEFT", 14, -20 - i * 22)
    text:SetText(i .. ". " .. line)
  end
  f.copy = input(f, 352, "Ctrl+C to copy")
  f.copy:SetPoint("BOTTOMLEFT", 14, 12)
  f:SetScript("OnShow", function()
    f.copy:SetText(copy)
    f.copy:SetFocus()
    f.copy:HighlightText()
  end)
  return f
end
local linker
function showLink()
  if not linker then
    linker = steps("MusturLink", "Link your Discord to sign up", {
      "Options, Social, Enable Discord Functionality",
      "Send this code in your guild's Discord, in the guild chat channel:",
    }, MusturDB.code)
    on("change", function()
      if isLinked(myName()) then linker:Hide() end
    end)
  end
  linker:Show()
end
local guide
local function showGuide()
  guide = guide or steps("MusturGuide", "Set up Mustur for your guild", {
    "Open the link below and press Set up your guild",
    "Follow the steps there. It takes about 10 minutes, once",
    "Then ask your members to download Mustur from the same link",
  }, "https://mustur.vercel.app")
  guide:Show()
end

local card
local function showCard(raid, beside)
  if not card then
    card = window("MusturCard", 350, 134, "")
    card.when = label(card, SOFT)
    card.when:SetPoint("TOPLEFT", 14, -34)
    card.bar = answerBar(card, function() return getRaid(card.id) end)
    card.bar:SetPoint("TOPLEFT", 14, -58)
    card.count = label(card, SOFT)
    card.count:SetPoint("BOTTOMLEFT", 14, 17)
    local open = button(card, "people", 20, "Who's coming", function()
      card:Hide()
      openRaids(card.id)
    end)
    open:SetPoint("BOTTOMRIGHT", -12, 11)
    function card.Paint()
      local shown = getRaid(card.id)
      if not shown then return card:Hide() end
      card.title:SetText(shown.title)
      card.when:SetText(dayAndTime(shown.t) .. "   " .. countdown(shown.t))
      card.count:SetText(shown.closed and "Signups are closed." or sortRaid(shown).count .. " of " .. shown.size .. " coming")
      card.bar:Paint()
    end
  end
  card.id = raid.id
  card:ClearAllPoints()
  if beside then
    card:SetPoint("TOPLEFT", beside, "TOPRIGHT", 6, -24)
  else
    card:SetPoint("CENTER", 0, 120)
  end
  card.Paint()
  card:Show()
end

local panel, selected, picked
local function current() return getRaid(selected) end

local RAIDS = {
  { "Molten Core", 40, 3, 9 },
  { "Onyxia's Lair", 40, 2, 9 },
  { "Blackwing Lair", 40, 4, 10 },
  { "Zul'Gurub", 20, 2, 5 },
  { "Ruins of Ahn'Qiraj", 20, 2, 5 },
  { "Temple of Ahn'Qiraj", 40, 4, 11 },
  { "Naxxramas", 40, 6, 11 },
  { "Upper Blackrock Spire", 10, 1, 3 },
}
local editor, editing
local function buildEditor(parent)
  editor = CreateFrame("Frame", nil, parent)
  editor:SetSize(196, 154)
  local back = fill(editor, "BACKGROUND", 0.1)
  back:SetAllPoints()
  local function field(x, y, width, tip)
    local box = input(editor, width, tip)
    box:SetPoint("TOPLEFT", x, y)
    return box
  end
  local function picker(x, width, items)
    local b = textButton(editor, width, function(b) showMenu(items(), b) end)
    b:SetPoint("TOPLEFT", x, -34)
    return b
  end
  local function count(name, tip, x)
    image(editor, name, 14, SOFT):SetPoint("TOPLEFT", x, -67)
    return field(x + 18, -62, 36, tip)
  end
  editor.name = field(6, -6, 156, "Name")
  local presets = button(editor, "down", 16, "Pick a raid", function(b)
    local items = {}
    for _, preset in ipairs(RAIDS) do
      table.insert(items, {
        preset[1],
        function()
          editor.name:SetText(preset[1])
          editor.size:SetText(preset[2])
          editor.tanks:SetText(preset[3])
          editor.heals:SetText(preset[4])
        end,
      })
    end
    showMenu(items, b)
  end)
  presets:SetPoint("TOPLEFT", 168, -10)
  function editor.SetTime(changes)
    local d = date("*t", editor.t)
    for key, value in pairs(changes) do
      d[key] = value
    end
    d.isdst = nil
    editor.t = time(d)
    editor.day.text:SetText(tidyDate(date("%a, %b %d", editor.t)))
    editor.hour.text:SetText(clock(editor.t))
  end
  editor.day = picker(6, 112, function()
    local items, d = {}, date("*t", now())
    for i = 0, 27 do
      local t = time({ year = d.year, month = d.month, day = d.day + i, hour = 12 })
      local day = date("*t", t)
      table.insert(items, {
        i == 0 and "Today" or i == 1 and "Tomorrow" or tidyDate(date("%A, %b %d", t)),
        function() editor.SetTime({ year = day.year, month = day.month, day = day.day }) end,
      })
    end
    return items
  end)
  editor.hour = picker(122, 68, function()
    local items = {}
    for half = 20, 47 do
      local hour, minute = floor(half / 2), half % 2 * 30
      table.insert(items, { clock(time({ year = 2026, month = 1, day = 1, hour = hour, min = minute })), function() editor.SetTime({ hour = hour, min = minute }) end })
    end
    return items
  end)
  editor.size = count("people", "Places", 8)
  editor.tanks = count("shield", "Tanks", 71)
  editor.heals = count("cross", "Healers", 134)
  editor.note = field(6, -90, 184, "Note")
  local function close()
    editing = nil
    refresh()
  end
  local function tool(name, x, tip, click)
    local b = button(editor, name, 18, tip, click)
    b:SetPoint("TOPLEFT", x, -126)
    return b
  end
  editor.weekly = tool("weekly", 8, "Every week", function(b) b:Activate(not b.active) end)
  editor.lock = tool("lock", 36, function() return editor.lock.active and "Open signups again" or "Close signups" end, function(b) b:Activate(not b.active) end)
  editor.trash = tool("trash", 64, "Call it off (click twice)", function(b)
    if not b.active then return b:Activate(true, RED) end
    saveRaid(editing.raid, { del = true, su = {}, gr = {} })
    close()
  end)
  local cancel = tool("x", 140, "Cancel", close)
  cancel:Activate(true, RED)
  editor.save = tool("check", 168, "Save", function()
    local fields = {
      title = strtrim(clean(editor.name:GetText()):gsub("[%[%]]", ""), " "),
      t = editor.t,
      size = max(1, min(80, tonumber(editor.size:GetText()) or 40)),
      tanks = tonumber(editor.tanks:GetText()) or 0,
      heals = tonumber(editor.heals:GetText()) or 0,
      note = editor.note:GetText():sub(1, 120),
    }
    if fields.title == "" then return say("Give the raid a name.") end
    local raid = editing.raid
    if raid then
      raid.rep, raid.closed = editor.weekly.active or nil, editor.lock.active or nil
      saveRaid(raid, fields)
    else
      fields.rep, fields.closed = editor.weekly.active or nil, editor.lock.active or nil
      selected = newRaid(fields).id
    end
    close()
  end)
  editor.save:Activate(true, GREEN)
end
local function edit(raid, day)
  if not canLead() then return say("Only officers can plan raids.") end
  if not isLinked(myName()) then return showLink() end
  openRaids(raid and raid.id)
  if not editor then return end
  editing = { raid = raid }
  editor.t = raid and raid.t or now() + DAY
  editor.SetTime(raid and {} or day or { hour = 20, min = 0, sec = 0 })
  editor.name:SetText(raid and raid.title or RAIDS[1][1])
  editor.size:SetText(raid and raid.size or RAIDS[1][2])
  editor.tanks:SetText(raid and raid.tanks or RAIDS[1][3])
  editor.heals:SetText(raid and raid.heals or RAIDS[1][4])
  editor.note:SetText(raid and raid.note or "")
  editor.weekly:Activate(raid and raid.rep or false)
  editor.lock:Activate(raid and raid.closed or false)
  editor.trash:Activate(false)
  editor.trash:SetShown(raid ~= nil)
  refresh()
end

local dragged
local function startDrag(name)
  if not canLead() then return end
  dragged = dragged or CreateFrame("Frame", nil, UIParent)
  if not dragged.text then
    dragged:SetSize(10, 10)
    dragged:SetFrameStrata("TOOLTIP")
    dragged.text = label(dragged)
    dragged.text:SetPoint("LEFT", 12, 0)
    dragged:SetScript("OnUpdate", function()
      local x, y = GetCursorPosition()
      local scale = UIParent:GetEffectiveScale()
      dragged:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    end)
  end
  dragged.name = name
  dragged.text:SetText(colored(name))
  dragged:Show()
end
local function moveTo(name, number, other)
  local raid = current()
  if number and not isLinked(name) then
    picked = nil
    refresh()
    return say(name .. " hasn't linked Discord yet.")
  end
  local groups = CopyTable(raid.gr)
  local from = groups[name]
  groups[name] = nil
  if number then
    if not isComing(raid.su[name]) then setAnswer(raid, name, "in", nil, myName()) end
    local last = panel.groups[number].seats[5].name
    if other or last then groups[other or last] = from end
    groups[name] = number
  end
  picked = nil
  setGroups(raid, groups)
end
local function stopDrag()
  if not dragged or not dragged:IsShown() then return end
  dragged:Hide()
  local number, other
  for i, group in ipairs(panel.groups) do
    if group:IsShown() and group:IsMouseOver() then
      number = i
      for _, seat in ipairs(group.seats) do
        if seat:IsMouseOver() then other = seat.name end
      end
    end
  end
  if other ~= dragged.name then moveTo(dragged.name, number, other) end
end
local function click(name, number)
  if not canLead() then return end
  if picked and number and current().gr[picked] ~= number then return moveTo(picked, number, panel.groups[number].seats[5].name and name) end
  picked = picked ~= name and name or nil
  refresh()
end

local function rosterOf(raid)
  local rank, names = tInvert(ANSWERS), silentMembers(raid)
  for name, answer in pairs(raid.su) do
    if answer.st ~= "none" then table.insert(names, name) end
  end
  local function place(name)
    local answer = raid.su[name]
    return rank[answer and answer.st or "none"], answer and tInvert(ROLES)[roleOf(answer.sp)] or 0
  end
  table.sort(names, function(a, b)
    local st, role = place(a)
    local otherSt, otherRole = place(b)
    if st ~= otherSt then return st < otherSt end
    if role ~= otherRole then return role < otherRole end
    return a < b
  end)
  return names
end
local function nextRole(class, spec)
  local role = roleOf(spec)
  for _ = 1, #ROLES do
    role = nextOf(ROLES, role)
    for _, id in ipairs(specsOf(class)) do
      if roleOf(id) == role then return id end
    end
  end
end
local function buildRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(214, 18)
  row:RegisterForDrag("LeftButton")
  row:SetScript("OnDragStart", function() startDrag(row.name) end)
  row:SetScript("OnDragStop", stopDrag)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(_, mouse)
    if mouse == "LeftButton" then click(row.name) end
  end)
  fill(row, "HIGHLIGHT", 0.07):SetAllPoints()
  row.mark = fill(row, "BACKGROUND", 0.2)
  row.mark:SetAllPoints()
  local function change(pick)
    return function()
      if not canLead() then return end
      local raid = current()
      local answer, class = raid.su[row.name], classOf(row.name, raid.su[row.name])
      if not isLinked(row.name) then return say(row.name .. " hasn't linked Discord yet.") end
      if class then setAnswer(raid, row.name, pick(answer and answer.st or "none", row.spec, class)) end
    end
  end
  row.st = button(row, nil, 14, function() return ANSWER[row.answer] end, change(function(st, spec) return nextOf(ANSWERS, st), spec, myName() end))
  row.role = button(row, nil, 14, function() return ROLE[roleOf(row.spec)] end, change(function(st, spec, class) return st, nextRole(class, spec), myName() end))
  row.play = button(row, nil, 14, function() return specName(row.spec) end, change(function(st, spec, class) return st, nextOf(specsOf(class), spec), myName() end))
  row.st:SetPoint("LEFT", 2, 0)
  row.role:SetPoint("LEFT", 22, 0)
  row.play:SetPoint("LEFT", 42, 0)
  row.text = label(row)
  row.text:SetPoint("LEFT", 64, 0)
  row.text:SetPoint("RIGHT")
  function row:Paint(raid, name)
    local answer, class = raid.su[name], classOf(name, raid.su[name])
    row.name, row.answer = name, answer and answer.st or "none"
    row.spec = answer and answer.sp or db().last[name] or class and class * 10 + 1
    setIcon(row.st.image, ANSWER_ICON[row.answer], TONE[row.answer] or FAINT)
    setIcon(row.role.image, ROLE_ICON[roleOf(row.spec)], SOFT)
    setSpec(row.play.image, row.spec)
    row.mark:SetShown(name == picked)
    row.text:SetText(colored(name, answer))
    row:SetAlpha(isComing(answer) and 1 or 0.6)
  end
  return row
end
local function buildGroup(parent, number)
  local group = CreateFrame("Button", nil, parent, "BackdropTemplate")
  skin(group, 0.5)
  group:SetScript("OnClick", function()
    if picked then click(nil, number) end
  end)
  group:SetSize(162, 77)
  group:SetPoint("TOPLEFT", 244 + (number - 1) % 2 * 166, -floor((number - 1) / 2) * 81)
  group.seats = {}
  for i = 1, 5 do
    local seat = CreateFrame("Button", nil, group)
    seat:SetSize(158, 15)
    seat:SetPoint("TOPLEFT", 2, 14 - i * 15)
    seat:RegisterForDrag("LeftButton")
    seat:SetScript("OnDragStart", function()
      if seat.name then startDrag(seat.name) end
    end)
    seat:SetScript("OnDragStop", stopDrag)
    seat:SetScript("OnClick", function() click(seat.name, number) end)
    fill(seat, "HIGHLIGHT", 0.07):SetAllPoints()
    seat.mark = fill(seat, "BACKGROUND", 0.2)
    seat.mark:SetAllPoints()
    seat.role = image(seat, nil, 13)
    seat.role:SetPoint("LEFT", 2, 0)
    seat.play = image(seat, nil, 13)
    seat.play:SetPoint("LEFT", 19, 0)
    seat.text = label(seat)
    seat.text:SetPoint("LEFT", 38, 0)
    seat.text:SetPoint("RIGHT")
    group.seats[i] = seat
  end
  function group:Paint(raid, names)
    for i, seat in ipairs(group.seats) do
      local name = names[i]
      seat.name = name
      seat.mark:SetShown(name ~= nil and name == picked)
      seat.role:SetShown(name ~= nil)
      seat.play:SetShown(name ~= nil)
      seat.text:SetText(name and colored(name, raid.su[name]) or "")
      if name then
        setIcon(seat.role, ROLE_ICON[roleOf(raid.su[name].sp)], SOFT)
        setSpec(seat.play, raid.su[name].sp)
      end
    end
  end
  return group
end

local function buildCard(parent)
  local c = CreateFrame("Button", nil, parent)
  c.back = fill(c, "BACKGROUND", 1)
  c.back:SetAllPoints()
  fill(c, "HIGHLIGHT", 0.05):SetAllPoints()
  c.title = label(c, INK, "GameFontHighlight")
  c.title:SetPoint("TOPLEFT", 10, -7)
  c.title:SetPoint("RIGHT", -52, 0)
  c.when = label(c, SOFT)
  c.when:SetPoint("TOPLEFT", 10, -24)
  c.count = label(c, SOFT)
  c.count:SetPoint("TOPRIGHT", -8, -8)
  c.lock = image(c, "lock", 13, YELLOW)
  c.lock:SetPoint("TOPRIGHT", -8, -22)
  c.bar = answerBar(c, function() return c.raid end)
  c.bar:SetPoint("TOPLEFT", 10, -46)
  c.tools = CreateFrame("Frame", nil, c)
  c.tools:SetSize(90, 20)
  c.tools:SetPoint("TOPLEFT", 10, -76)
  for i, tool in ipairs({
    { "pencil", "Edit", function() edit(c.raid) end },
    { "grid", "Set in raid", function() applyGroups(c.raid) end },
    { "invite", "Invite everyone", function() inviteAll(c.raid) end },
  }) do
    button(c.tools, tool[1], 18, tool[2], tool[3]):SetPoint("LEFT", i * 28 - 28, 0)
  end
  tooltip(c, function()
    if c.raid.note ~= "" then return c.raid.title, c.raid.note end
  end)
  c:SetScript("OnClick", function()
    selected, picked = c.raid.id, nil
    refresh()
  end)
  function c:Paint(raid)
    local open, lead = raid.id == selected, canLead()
    c.raid = raid
    c.title:SetText(raid.title)
    c.when:SetText(dayName(raid.t) .. ", " .. clock(raid.t))
    c.count:SetText(sortRaid(raid).count .. "/" .. raid.size)
    c.lock:SetShown(raid.closed or false)
    c.back:SetAlpha(open and 0.1 or 0.03)
    c.bar:SetShown(open)
    c.tools:SetShown(open and lead)
    c.bar:Paint()
    c:SetSize(196, not open and 44 or lead and 104 or 74)
  end
  return c
end

local function buildPanel()
  panel = CreateFrame("Frame", nil, UIParent)
  panel:Hide()
  local list = scroller(panel)
  list:SetPoint("TOPLEFT", 0, -60)
  list:SetPoint("BOTTOMLEFT", 0, 28)
  list:SetWidth(200)
  local cards = pool(function() return buildCard(list.child) end)
  buildEditor(list.child)
  local main = CreateFrame("Frame", nil, panel)
  main:SetPoint("TOPLEFT", 212, 0)
  main:SetPoint("BOTTOMRIGHT")
  local totals = {}
  for i, role in ipairs(ROLES) do
    image(main, ROLE_ICON[role], 14, SOFT):SetPoint("TOPLEFT", i * 56 - 54, -1)
    totals[role] = label(main)
    totals[role]:SetPoint("TOPLEFT", i * 56 - 35, -2)
  end
  local members = scroller(main)
  members:SetPoint("TOPLEFT", 0, -22)
  members:SetPoint("BOTTOMLEFT", 0, 28)
  members:SetWidth(232)
  local rows = pool(function() return buildRow(members.child) end)
  panel.groups = {}
  for number = 1, 8 do
    panel.groups[number] = buildGroup(main, number)
  end

  function panel.Paint()
    local raids = listRaids()
    if not current() then selected = raids[1] and raids[1].id end
    cards:Reset()
    if editing and (not canLead() or editing.raid and not getRaid(editing.raid.id)) then editing = nil end
    editor:SetShown(editing ~= nil)
    local y = 0
    local function place(f)
      f:SetPoint("TOPLEFT", 0, -y)
      y = y + f:GetHeight() + 2
    end
    if editing and not editing.raid then place(editor) end
    for _, raid in ipairs(raids) do
      if editing and editing.raid == raid then
        place(editor)
      else
        local c = cards:Get()
        c:Paint(raid)
        place(c)
      end
    end
    list:Fit(y)
    local raid = current()
    main:SetShown(raid ~= nil)
    if not raid then return end
    local board, seated = sortRaid(raid), {}
    for number = 1, 8 do
      seated[number] = {}
    end
    for _, role in ipairs(ROLES) do
      local need = role == "T" and raid.tanks or role == "H" and raid.heals or 0
      totals[role]:SetText(#board[role] .. (need > 0 and "/" .. need or ""))
      totals[role]:SetTextColor(unpack(#board[role] < need and YELLOW or INK))
      for _, entry in ipairs(board[role]) do
        local group = seated[raid.gr[entry.name]]
        if group and #group < 5 then table.insert(group, entry.name) end
      end
    end
    for number, group in ipairs(panel.groups) do
      group:SetShown(number <= math.ceil(raid.size / 5))
      group:Paint(raid, seated[number])
    end
    local names = rosterOf(raid)
    rows:Reset()
    for i, name in ipairs(names) do
      local row = rows:Get()
      row:SetPoint("TOPLEFT", 0, 18 - i * 18)
      row:Paint(raid, name)
    end
    members:Fit(#names * 18)
  end
  panel:SetScript("OnShow", function()
    C_GuildInfo.GuildRoster()
    panel.Paint()
  end)
end

local tab, active
local TABS = {
  ChatTab = "CHAT",
  RosterTab = "ROSTER",
  GuildBenefitsTab = "GUILD_BENEFITS",
  GuildInfoTab = "GUILD_INFO",
  GuildPreferredPlaySettingsTab = "GUILD_PREFERRED_PLAY_SETTINGS",
}
local covered = {}
local function cover()
  for _, mode in pairs(COMMUNITIES_FRAME_DISPLAY_MODES) do
    for _, key in ipairs(mode) do
      local f = CommunitiesFrame[key]
      if type(f) == "table" and f.IsShown and f:IsShown() then
        covered[f] = true
        f:Hide()
      end
    end
  end
end
local function markTabs()
  for key, mode in pairs(TABS) do
    local other = CommunitiesFrame[key]
    if other then other:SetChecked(not active and CommunitiesFrame.displayMode == COMMUNITIES_FRAME_DISPLAY_MODES[mode]) end
  end
  tab:SetChecked(active)
end
local function leaveTab(changed)
  if not active then return end
  active = false
  panel:Hide()
  if not changed then
    for f in pairs(covered) do
      f:Show()
    end
  end
  covered = {}
  markTabs()
end
local function enterTab()
  if active then return markTabs() end
  active = CommunitiesFrame.displayMode or true
  cover()
  if not panel then buildPanel() end
  panel:SetParent(CommunitiesFrame)
  panel:SetPoint("TOPLEFT", 14, -66)
  panel:SetPoint("BOTTOMRIGHT", -14, 5)
  panel:SetFrameLevel(CommunitiesFrame:GetFrameLevel() + 20)
  panel:Show()
  markTabs()
end
local function placeTab()
  local last
  for _, key in ipairs({ "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }) do
    local other = CommunitiesFrame[key]
    if other and other:IsShown() then last = other end
  end
  tab:SetShown(last ~= nil)
  if last then tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -20) end
end
local function paintBadge()
  if not tab then return end
  tab.add:SetShown(canLead())
  local open = 0
  for _, raid in ipairs(listRaids()) do
    local answer = raid.su[myName()]
    if (not answer or answer.st == "none") and not raid.closed then open = open + 1 end
  end
  tab.badge:SetShown(open > 0)
  tab.badge.text:SetText(open)
end
local function buildTab()
  if tab then return end
  tab = CreateFrame("CheckButton", nil, CommunitiesFrame, "RightSideTabTemplate")
  tab.tooltip = "Raids"
  tab.Icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
  tab.badge = CreateFrame("Frame", nil, tab)
  tab.badge:SetSize(18, 18)
  tab.badge:SetPoint("CENTER", tab, "TOPRIGHT", -2, -2)
  local dot = tab.badge:CreateTexture(nil, "ARTWORK")
  dot:SetAllPoints()
  dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  dot:SetVertexColor(0.72, 0.16, 0.12)
  tab.badge.text = label(tab.badge)
  tab.badge.text:SetPoint("CENTER")
  tab:SetScript("OnClick", enterTab)
  tab.add = button(tab, "plus", 18, "New raid", function() edit() end)
  tab.add:SetPoint("TOP", tab, "BOTTOM", 0, -4)
  tell("window")
  hooksecurefunc(CommunitiesFrame, "SetDisplayMode", function()
    leaveTab(CommunitiesFrame.displayMode ~= active)
    placeTab()
    markTabs()
  end)
  hooksecurefunc(CommunitiesFrame, "UpdateCommunitiesTabs", function()
    placeTab()
    if active then markTabs() end
  end)
  hooksecurefunc(CommunitiesFrame, "ValidateDisplayMode", function()
    if active then cover() end
  end)
  CommunitiesFrame:HookScript("OnShow", placeTab)
  CommunitiesFrame:HookScript("OnHide", function() leaveTab() end)
  placeTab()
  paintBadge()
end

function openRaids(id)
  selected = id or selected
  if not guildName() then return say("Raids belong to a guild, and you're not in one.") end
  if InCombatLockdown() then return say("Not in a fight.") end
  C_AddOns.LoadAddOn("Blizzard_Communities")
  buildTab()
  if not CommunitiesFrame:IsShown() then ToggleGuildFrame() end
  enterTab()
  refresh()
  if IsGuildLeader() and not db().guided then
    db().guided = true
    showGuide()
  end
end
function Mustur_Toggle()
  if panel and panel:IsVisible() then
    HideUIPanel(CommunitiesFrame)
  else
    openRaids()
  end
end

local calendarReady, addButton
local chips = {}
local function dayOf(cell)
  local d = date("*t", time({ year = CalendarFrame.viewedYear, month = CalendarFrame.viewedMonth + (cell.monthOffset or 0), day = cell.day or 1, hour = 12 }))
  return d.year * 10000 + d.month * 100 + d.day, d
end
local function buildChip(cell, i)
  local chip = CreateFrame("Button", nil, cell)
  chip:SetSize(82, 25)
  chip:SetPoint("TOPLEFT", 5, 7 - i * 27)
  chip:SetFrameLevel(cell:GetFrameLevel() + 6)
  local back = chip:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.05, 0.05, 0.06, 0.86)
  fill(chip, "HIGHLIGHT", 0.1):SetAllPoints()
  chip.edge = fill(chip, "ARTWORK", 1)
  chip.edge:SetWidth(2)
  chip.edge:SetPoint("TOPLEFT")
  chip.edge:SetPoint("BOTTOMLEFT")
  chip.title = label(chip)
  chip.title:SetPoint("TOPLEFT", 6, -2)
  chip.title:SetPoint("RIGHT", -2, 0)
  chip.when = label(chip, SOFT)
  chip.when:SetPoint("BOTTOMLEFT", 6, 2)
  chip:SetScript("OnClick", function() showCard(chip.raid, CalendarFrame) end)
  return chip
end
local function paintCalendar()
  if not calendarReady or not CalendarFrame:IsShown() then return end
  local days = {}
  for _, raid in ipairs(listRaids(true)) do
    local d = serverDate(raid.t)
    local key = d.year * 10000 + d.month * 100 + d.day
    days[key] = days[key] or {}
    table.insert(days[key], raid)
  end
  for i = 1, 42 do
    local cell = _G["CalendarDayButton" .. i]
    local raids = days[dayOf(cell)] or {}
    chips[cell] = chips[cell] or { buildChip(cell, 1), buildChip(cell, 2) }
    for n, chip in ipairs(chips[cell]) do
      local raid = raids[n]
      chip.raid = raid
      chip:SetShown(raid ~= nil)
      if raid then
        chip.edge:SetVertexColor(unpack(toneOf(raid.su[myName()])))
        chip.title:SetText(raid.title)
        chip.when:SetText((tidyDate(date("!%I:%M %p", serverTime(raid.t))):gsub(":00", "")) .. "  " .. sortRaid(raid).count .. "/" .. raid.size)
      end
    end
  end
end
local function buildCalendar()
  if calendarReady then return end
  calendarReady = true
  addButton = button(CalendarFrame, "plus", 14, "Plan a raid on this day", function(b)
    local _, d = dayOf(b.cell)
    edit(nil, { year = d.year, month = d.month, day = d.day, hour = 20, min = 0, sec = 0 })
  end)
  addButton:Hide()
  local function hide(cell)
    if not cell:IsMouseOver() then addButton:Hide() end
  end
  addButton:HookScript("OnLeave", function() hide(addButton.cell) end)
  for i = 1, 42 do
    local cell = _G["CalendarDayButton" .. i]
    cell:HookScript("OnLeave", hide)
    cell:HookScript("OnEnter", function()
      local today = serverDate(now())
      addButton:SetShown(canLead() and dayOf(cell) >= today.year * 10000 + today.month * 100 + today.day)
      addButton.cell = cell
      addButton:SetParent(cell)
      addButton:SetFrameLevel(cell:GetFrameLevel() + 8)
      addButton:ClearAllPoints()
      addButton:SetPoint("TOPRIGHT", -3, -3)
    end)
  end
  hooksecurefunc("CalendarFrame_Update", paintCalendar)
  paintCalendar()
end

local waiting = false
function refresh()
  if waiting then return end
  waiting = true
  later(0.1, function()
    waiting = false
    if panel and panel:IsVisible() then panel.Paint() end
    if card and card:IsShown() then card.Paint() end
    paintBadge()
    paintCalendar()
  end)
end
for _, event in ipairs({ "raid", "answer", "groups", "change" }) do
  on(event, refresh)
end

local toasts, spare, stack = {}, {}, nil
local function layoutToasts()
  for i, f in ipairs(toasts) do
    f:SetPoint("TOPLEFT", stack, 0, 48 - i * 48)
  end
end
local function dropToast(f)
  f:Hide()
  tDeleteItem(toasts, f)
  table.insert(spare, f)
  layoutToasts()
end
local function buildToast()
  local f = CreateFrame("Button", nil, stack, "BackdropTemplate")
  skin(f)
  f:SetSize(300, 44)
  f.image = image(f, nil, 24)
  f.image:SetPoint("LEFT", 10, 0)
  f.title = label(f, INK, "GameFontHighlight")
  f.title:SetPoint("TOPLEFT", 44, -8)
  f.text = label(f, SOFT)
  f.text:SetPoint("BOTTOMLEFT", 44, 8)
  f.invite = button(f, "invite", 20, "Invite everyone", function()
    dropToast(f)
    inviteAll(f.raid)
  end)
  f.invite:SetPoint("RIGHT", -10, 0)
  f:SetScript("OnClick", function()
    dropToast(f)
    if f.raid then openRaids(f.raid.id) end
  end)
  f:SetScript("OnUpdate", function(_, elapsed)
    f.left = f:IsMouseOver() and max(f.left, 2) or f.left - elapsed
    f:SetAlpha(min(1, f.left))
    if f.left <= 0 then dropToast(f) end
  end)
  return f
end
function toast(o)
  if not stack then
    stack = CreateFrame("Frame", nil, UIParent)
    stack:SetSize(300, 10)
    stack:SetPoint("TOP", 0, -52)
    stack:SetFrameStrata("FULLSCREEN")
  end
  local f
  for _, other in ipairs(toasts) do
    if o.key and other.key == o.key then f = other end
  end
  if not f then
    if #toasts == 4 then dropToast(toasts[1]) end
    f = table.remove(spare) or buildToast()
    table.insert(toasts, f)
  end
  f.key, f.raid, f.left = o.key, o.raid, o.stay or 8
  setIcon(f.image, ANSWER_ICON[o.st], TONE[o.st])
  f.title:SetText(o.title)
  f.text:SetText(o.text)
  f.invite:SetShown(o.invite or false)
  f:SetAlpha(1)
  f:Show()
  layoutToasts()
end

local news = {}
on("answer", function(raid, name, answer, mine)
  if mine or not settled or not canLead() or answer.st == "none" or answer.t < now() - 180 then return end
  table.insert(news, { raid = raid, name = name, answer = answer })
  if #news > 1 then return end
  later(1.2, function()
    local count = sortRaid(raid).count .. " of " .. raid.size
    if #news > 2 then
      toast({ st = "in", title = #news .. " new answers", text = raid.title .. ": " .. count, raid = raid })
    else
      for _, item in ipairs(news) do
        toast({
          st = item.answer.st,
          title = colored(item.name, item.answer),
          text = item.raid.title .. ": " .. sortRaid(item.raid).count .. " of " .. item.raid.size,
          raid = item.raid,
        })
      end
    end
    news = {}
  end)
end)
on("raid", function(raid, mine, before)
  if mine or not before or before.del or before.t < now() then return end
  if raid.del then
    toast({ st = "out", title = before.title .. " is called off", text = dayAndTime(before.t), stay = 12 })
  elseif raid.t ~= before.t then
    toast({ st = "maybe", title = raid.title .. " moved", text = "Now " .. dayAndTime(raid.t), stay = 12, raid = raid })
  end
end)
local queued = {}
on("answer", function(raid)
  local was = queued[raid.id]
  queued[raid.id] = false
  for _, entry in ipairs(sortRaid(raid).wait) do
    if entry.name == myName() then queued[raid.id] = true end
  end
  if was and not queued[raid.id] and isComing(raid.su[myName()]) then
    toast({ st = "in", title = "A place opened up: you're in", text = raid.title .. ", " .. dayAndTime(raid.t), stay = 12, raid = raid })
  end
end)

local question
local asked = {}
local function askNext()
  if IsInInstance() or InCombatLockdown() or question and question:IsShown() or panel and panel:IsVisible() then return end
  for _, raid in ipairs(listRaids()) do
    local answer, left = raid.su[myName()], raid.t - now()
    if isComing(answer) and left > 0 and left < HOUR / 2 and not asked["soon" .. raid.id] then
      asked["soon" .. raid.id] = true
      toast({
        st = "maybe",
        title = raid.title .. " starts " .. countdown(raid.t),
        text = sortRaid(raid).count .. " of " .. raid.size .. " coming",
        stay = 20,
        raid = raid,
        invite = canLead(),
      })
    elseif (not answer or answer.st == "none") and left > 0 and left < 7 * DAY and not raid.closed and UnitLevel("player") >= 55 and not asked[raid.id] then
      asked[raid.id] = true
      if not question then
        question = window("MusturQuestion", 350, 104, "")
        question:ClearAllPoints()
        question:SetPoint("TOP", 0, -140)
        question.when = label(question, SOFT)
        question.when:SetPoint("TOPLEFT", 14, -34)
        question.bar = answerBar(question, function() return getRaid(question.id) end, function()
          question:Hide()
          later(1, askNext)
        end)
        question.bar:SetPoint("TOPLEFT", 14, -62)
      end
      question.id = raid.id
      question.title:SetText("Are you coming? " .. raid.title)
      question.when:SetText(dayAndTime(raid.t))
      question.bar:Paint()
      question:Show()
      return
    end
  end
end
on("raid", function(_, mine)
  if not mine then later(4, askNext) end
end)

local function buildMinimapButton()
  local b = CreateFrame("Button", nil, Minimap)
  b:SetSize(28, 28)
  b:SetFrameLevel(8)
  b:RegisterForDrag("LeftButton")
  local picture = b:CreateTexture(nil, "ARTWORK")
  picture:SetSize(18, 18)
  picture:SetPoint("CENTER")
  picture:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ring:SetSize(48, 48)
  ring:SetPoint("TOPLEFT")
  local function place()
    local angle, radius = MusturDB.angle or 3.75, Minimap:GetWidth() / 2 + 6
    b:ClearAllPoints()
    b:SetPoint("CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
  end
  local function follow()
    local x, y = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    MusturDB.angle = math.atan2(cursorY / scale - y, cursorX / scale - x)
    place()
  end
  b:SetScript("OnDragStart", function() b:SetScript("OnUpdate", follow) end)
  b:SetScript("OnDragStop", function() b:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", Mustur_Toggle)
  tooltip(b, "Raids")
  place()
end

SLASH_MUSTUR1 = "/mustur"
SlashCmdList.MUSTUR = function(text)
  if text == "setup" then return showGuide() end
  Mustur_Toggle()
end

on("ADDON_LOADED", function(name)
  if name == "Mustur" then
    MusturDB = MusturDB or {}
    MusturDB.guilds, MusturDB.mine = MusturDB.guilds or {}, MusturDB.mine or {}
    if not MusturDB.code then
      MusturDB.code = "mustur-"
      for _ = 1, 4 do
        local i = math.random(#LETTERS)
        MusturDB.code = MusturDB.code .. LETTERS:sub(i, i)
      end
    end
  elseif name == "Blizzard_Communities" then
    buildTab()
  elseif name == "Blizzard_Calendar" then
    buildCalendar()
  end
end)
on("PLAYER_LOGIN", function()
  MusturDB.mine[myName()] = true
  C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  C_GuildInfo.GuildRoster()
  buildMinimapButton()
  if CommunitiesFrame then buildTab() end
  if CalendarFrame then buildCalendar() end
  later(12, function()
    repeatWeekly()
    hello(true)
    later(10, askNext)
    later(20, function() settled = true end)
  end)
  C_Timer.NewTicker(60, function()
    askNext()
    refresh()
  end)
end)
