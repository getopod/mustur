import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { Lua } from 'wasmoon-lua5.1';

process.env.TZ = 'UTC';
process.env.VERCEL_PROJECT_PRODUCTION_URL = 'mustur-test-guild.vercel.app';
const { GET, POST, file, queue, read, tick } = await import('./bot.js');

const NOW = Math.floor(Date.now() / 1000);
const DAY = 86400;
const FAKE = `
local timers, scripts = {}, {}
clock, sent, chat, errors, group, invited, players = 1000, {}, {}, {}, {}, {}, {}
function GetTime() return clock end
function GetServerTime() return start + clock - 1000 end
time = function(t) return t and os.time(t) or GetServerTime() end
date = os.date
C_Timer = { After = function(wait, fn) table.insert(timers, { clock + wait, fn }) end, NewTicker = function() end }
function tick(seconds)
  clock = clock + seconds
  local due = timers
  timers = {}
  for _, timer in ipairs(due) do
    if timer[1] <= clock then
      local good, problem = pcall(timer[2])
      if not good then table.insert(errors, problem) end
    else table.insert(timers, timer) end
  end
end
local function thing()
  return setmetatable({}, { __index = function(t, key)
    if type(key) ~= "string" or not key:match("^%u") or key:match("Tab$") then return end
    if key == "Icon" then return thing() end
    if key == "GetText" then return function() return rawget(t, "value") or "" end end
    if key == "SetText" then return function(_, value) t.value = tostring(value) if t.OnTextChanged then t.OnTextChanged(t) end end end
    if key == "SetScript" or key == "HookScript" then return function(_, name, fn)
      if name == "OnEvent" then table.insert(scripts, fn) end
      rawset(t, name, fn)
      if name == "OnKeyDown" then keyDown = fn end
    end end
    if key == "GetScript" then return function(_, name) return rawget(t, name) end end
    if key == "Hide" then return function() t.off = true end end
    if key == "Show" then return function() t.off = false end end
    if key == "SetShown" then return function(_, on) t.off = not on end end
    if key == "IsShown" or key == "IsVisible" then return function() return not t.off end end
    if key == "IsMouseOver" then return function() return t.over or false end end
    if key == "GetCenter" then return function() return 1, 1 end end
    if key:match("^Get.*Scroll") then return function() return 0 end end
    if key:match("^Create") or key == "GetChildren" then return function() return thing() end end
    if key:match("^Get") then return function() return 60 end end
    return function() end
  end })
end
function CreateFrame() return thing() end
UIParent, Minimap, GameTooltip, CommunitiesFrame, CalendarFrame, UISpecialFrames, SlashCmdList = thing(), thing(), thing(), thing(), thing(), {}, {}
CommunitiesFrame.ChatTab, CommunitiesFrame.displayMode = thing(), "chat"
guildWindow = {}
CommunitiesFrame.Chat = { AddMessage = function(_, text, epoch, member) table.insert(guildWindow, { text, epoch, member }) end, MessageFrame = { RemoveMessagesByPredicate = function(_, drop)
  for i = #guildWindow, 1, -1 do local text, epoch, member = unpack(guildWindow[i]) if drop(text, 1, 1, 1, 1, 1, epoch and { epoch = epoch * 1000000 }, member) then table.remove(guildWindow, i) end end
end } }
CalendarFrame.viewedYear, CalendarFrame.viewedMonth = 2027, 1
COMMUNITIES_FRAME_DISPLAY_MODES = { CHAT = { "Chat" } }
for i = 1, 42 do
  local cell = thing()
  cell.day = i
  _G["CalendarDayButton" .. i] = cell
end
function fire(...) for _, fn in ipairs(scripts) do fn(nil, ...) end end
function hooksecurefunc(owner, name, fn)
  local old = owner == CommunitiesFrame.Chat and owner[name]
  if old then owner[name] = function(...) old(...) fn(...) end end
end
function tInvert(t) local out = {} for k, v in pairs(t) do out[v] = k end return out end
function tDeleteItem(t, item) for i = #t, 1, -1 do if t[i] == item then table.remove(t, i) end end end
function CopyTable(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end
function strtrim(s) return s:match("^%s*(.-)%s*$") end
function strsplit(by, s) local out = {} for part in (s .. by):gmatch("(.-)" .. by) do table.insert(out, part) end return unpack(out) end
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { WrapTextInColorCode = function(_, text) return text end } end })
C_ChatInfo = {
  RegisterAddonMessagePrefix = function() end,
  InChatMessagingLockdown = function() return false end,
  SendAddonMessage = function(prefix, text, channel, target) assert(#text <= 255) table.insert(sent, { prefix, text, channel, target }) return 0 end,
}
guildSaid = {}
C_ChatInfo.SendChatMessage = function(text) assert(#text <= 255) if muted then return end table.insert(guildSaid, text) fire("CHAT_MSG_GUILD", text, "x") end
ChatFrameUtil = { AddMessageEventFilter = function(_, fn) filter = fn end }
function math.random(n) return n and math.ceil(n / 2) or 0.5 end
C_GuildInfo = { GuildRoster = function() fire("GUILD_ROSTER_UPDATE") end }
C_DateAndTime = { GetServerTimeLocal = function() return GetServerTime() - 28800 end }
C_AddOns = { LoadAddOn = function() end }
C_PartyInfo = { InviteUnit = function(name) table.insert(invited, name) end, ConvertToRaid = function() end }
function UnitName() return first, last end
function UnitClass() return "x", class end
function GetCurrentKeyBoardFocus() end
function IsGuildLeader() return false end
C_Club = { GetMemberInfo = function(_, member) return { guid = member } end }
function UnitGUID() return first .. last end
function UnitLevel() return 60 end
function GetGuildInfo() return "Managed Expectations" end
function IsInGuild() return true end
function IsInInstance() return false end
function InCombatLockdown() return false end
function IsInRaid() return #group > 5 end
function IsInGroup() return #group > 0 end
function UnitIsGroupLeader() return true end
function GetNumGroupMembers() return #group end
function GetRaidRosterInfo(i) return unpack(group[i]) end
function SetRaidSubgroup(i, number) group[i][3] = number end
function ToggleGuildFrame() end
function HideUIPanel() end
function GetNumGuildMembers() return #players end
function GetGuildRosterInfo(i) local p = players[i] return p[1], p[3], p[4], 60, "", "", "", "", true, 0, p[2] end
function newest() local found for _, raid in pairs(MusturDB.guilds["Managed Expectations"].events) do if not found or raid.v > found.v then found = raid end end return found end
function find(title) for _, raid in pairs(MusturDB.guilds["Managed Expectations"].events) do if raid.title == title and not raid.del then return raid end end end
`;
const EXPORTS = 'M = { answerRaid = answerRaid, newRaid = newRaid, saveRaid = saveRaid, setAnswer = setAnswer, getRaid = getRaid, sortRaid = sortRaid, db = db, setGroups = setGroups, applyGroups = applyGroups, inviteAll = inviteAll, canLead = canLead, nameOf = nameOf, openRaids = openRaids, edit = edit, showCard = showCard, buildCalendar = buildCalendar, repeatWeekly = repeatWeekly, hash = hash, drag = startDrag, drop = stopDrag, click = click, editor = function() return editor end, editing = function() return editing end, rosterOf = rosterOf, groups = function() return panel.groups end }';
const BIT = {
  band: (...n) => n.reduce((a, b) => a & b) >>> 0,
  bor: (...n) => n.reduce((a, b) => a | b) >>> 0,
  bxor: (...n) => n.reduce((a, b) => a ^ b) >>> 0,
  bnot: (n) => ~n >>> 0,
  lshift: (n, by) => (n << by) >>> 0,
  rshift: (n, by) => n >>> by,
};
const PLAYERS = [
  ['Guild Master', 'WARRIOR', 'Guild Master', 0],
  ['Geto-Pod', 'PALADIN', 'Raider', 5],
  ['Mira Vale', 'PRIEST', 'Raid Officer', 3],
  ['Tom Ash', 'MAGE', 'Raider', 5],
];

async function login(name, seconds = 0, linked = true) {
  const lua = await Lua.create();
  const [, kind] = PLAYERS.find(([full]) => full.replace('-', ' ') === name);
  const [first, last] = name.split(' ');
  const run = (code) => lua.doStringSync(code);
  lua.ctx.bit = BIT;
  run(`start, first, last, class = ${NOW + seconds}, "${first}", "${last}", "${kind}"`);
  run(FAKE);
  for (const [full, type, title, rank] of PLAYERS) run(`table.insert(players, { "${full}", "${type}", "${title}", ${rank} })`);
  run('EventRegistry = nil');
  run(readFileSync(new URL('./Mustur/Mustur.lua', import.meta.url), 'utf8') + '\n' + EXPORTS);
  run(`fire("ADDON_LOADED", "Mustur") ${linked ? 'MusturDB.linked = true' : ''} fire("PLAYER_LOGIN")`);
  return { name, run, get: (code) => run('return ' + code) };
}
function pass(players, seconds) {
  for (let i = 0; i < seconds * 2; i++) {
    for (const from of players) {
      from.run('tick(0.5)');
      const lines = from.get('(function() local out = {} for i, m in ipairs(sent) do out[i] = m[3] .. "\\n" .. (m[4] or "") .. "\\n" .. m[2] end sent = {} return table.concat(out, "\\1") end)()');
      for (const line of lines.split('\x01').filter(Boolean)) {
        const [channel, target, text] = line.split('\n');
        for (const to of players) if (!target || to.name === target.replace('-', ' ')) to.run(`fire("CHAT_MSG_ADDON", "Mustur1", ${JSON.stringify(text).replace(/\\t/g, '\\009')}, "${channel}", "${from.name.replace(' ', '-')}")`);
      }
    }
  }
}
const calm = (players) => players.forEach((p) => assert.equal(p.get('table.concat(errors, "|")'), ''));
const MOLTEN = 'M.newRaid({ title = "Molten Core", t = GetServerTime() + 86400, size = 40, tanks = 3, heals = 9, note = "" })';

test('raids and answers reach everyone, and only officers plan', async () => {
  const [master, dev, officer, raider] = await Promise.all(PLAYERS.map(([full]) => login(full.replace('-', ' '))));
  const all = [master, dev, officer, raider];
  pass(all, 40);
  assert.deepEqual(all.map((p) => p.get('M.canLead()')), [true, true, true, false]);
  dev.run(MOLTEN);
  pass(all, 4);
  raider.run('M.setAnswer(find("Molten Core"), "Tom Ash", "in", 72)');
  pass(all, 4);
  assert.deepEqual(all.map((p) => p.get('find("Molten Core").su["Tom Ash"].sp')), [72, 72, 72, 72]);
  raider.run('M.saveRaid(find("Molten Core"), { title = "Mine" })');
  pass(all, 4);
  assert.ok(master.get('find("Molten Core") ~= nil'));
  officer.run('M.setAnswer(find("Molten Core"), "Guild Master", "late", 11, "Mira Vale")');
  officer.run('M.setGroups(find("Molten Core"), { ["Tom Ash"] = 1 })');
  pass(all, 4);
  assert.equal(master.get('find("Molten Core").gr["Tom Ash"]'), 1);
  const late = await login('Tom Ash', 200);
  pass([master, late], 40);
  assert.equal(late.get('find("Molten Core").su["Guild Master"].st'), 'late');
  officer.run('M.saveRaid(find("Molten Core"), { del = true, su = {}, gr = {} })');
  pass(all, 4);
  assert.ok(master.get('find("Molten Core") == nil'));
  calm([...all, late]);
});

test('every window opens, groups are set, invites go out', async () => {
  const dev = await login('Geto Pod');
  pass([dev], 40);
  dev.run(MOLTEN);
  dev.run('for _, name in ipairs({ "Tom Ash", "Mira Vale", "Geto Pod" }) do M.setAnswer(find("Molten Core"), name, "in") end');
  dev.run('M.openRaids() M.edit() M.edit(find("Molten Core")) M.showCard(find("Molten Core")) M.buildCalendar() M.setGroups(find("Molten Core"), { ["Tom Ash"] = 1 }) M.inviteAll(find("Molten Core"))');
  pass([dev], 5);
  assert.equal(dev.get('#invited'), 2);
  dev.run('for i = 1, 6 do group[i] = { i == 1 and "Tom Ash" or "Other " .. i, 0, 5 } end M.applyGroups(find("Molten Core"))');
  assert.equal(dev.get('group[1][3]'), 1);
  assert.deepEqual(['Geto-Pod', 'Geto Pod-Realm', 'Geto-Pod-Realm', 'Geto Pod-'].map((n) => dev.get(`M.nameOf("${n}")`)), Array(4).fill('Geto Pod'));
  calm([dev]);
});

test('officers drag or click people into groups', async () => {
  const dev = await login('Geto Pod');
  pass([dev], 40);
  dev.run(`${MOLTEN} raid = find("Molten Core") M.setAnswer(raid, "Tom Ash", "in", 72) M.setAnswer(raid, "Mira Vale", "in", 31) M.openRaids()`);
  dev.run('tick(5)');
  dev.run('for _, name in ipairs({ "Tom Ash", "Mira Vale", "Guild Master" }) do M.db().linked[name] = true end');
  const drop = (name, group) => dev.run(`M.drag("${name}") for i, g in ipairs(M.groups()) do g.over = i == ${group} end M.drop()`);
  assert.equal(dev.get('table.concat(M.rosterOf(raid), ",")'), 'Mira Vale,Tom Ash,Geto Pod,Guild Master');
  drop('Tom Ash', 2);
  drop('Guild Master', 2);
  drop('Mira Vale', 3);
  assert.deepEqual([dev.get('raid.gr["Tom Ash"]'), dev.get('raid.gr["Guild Master"]'), dev.get('raid.su["Guild Master"].st'), dev.get('raid.gr["Mira Vale"]')], [2, 2, 'in', 3]);
  drop('Tom Ash', 0);
  assert.ok(dev.get('raid.gr["Tom Ash"] == nil'));
  dev.run('M.click("Tom Ash") M.click(nil, 4)');
  assert.equal(dev.get('raid.gr["Tom Ash"]'), 4);
  dev.run('M.click("Tom Ash", 4) M.click("Guild Master", 2)');
  assert.deepEqual([dev.get('raid.gr["Tom Ash"]'), dev.get('raid.gr["Guild Master"]')], [2, 2]);
  calm([dev]);
});

test('raids are added and edited in the list', async () => {
  const dev = await login('Geto Pod');
  pass([dev], 40);
  dev.run('M.edit() M.editor().name:SetText("Zul Gurub") M.editor().size:SetText(20) M.editor().save:OnClick()');
  assert.deepEqual([dev.get('find("Zul Gurub").size'), dev.get('M.editing() == nil')], [20, true]);
  dev.run('M.edit(find("Zul Gurub")) M.editor().name:SetText("Onyxia") M.editor().weekly:OnClick() M.editor().save:OnClick()');
  assert.deepEqual([dev.get('find("Zul Gurub") == nil'), dev.get('find("Onyxia").rep'), dev.get('find("Onyxia").size')], [true, true, 20]);
  dev.run('M.edit(find("Onyxia")) M.editor().trash:OnClick() M.editor().trash:OnClick()');
  assert.ok(dev.get('find("Onyxia") == nil'));
  calm([dev]);
});

let saved, calls;
file.read = async () => ({ data: saved && JSON.parse(saved.text), tag: saved?.tag });
file.write = async (data, tag) => {
  if (tag !== saved?.tag) return false;
  saved = { text: JSON.stringify(data), tag: (tag || 0) + 1 };
  return true;
};
let job;
queue.later = async (next) => void (job = next);
const reset = () => ([saved, calls, job] = [undefined, [], undefined]);

test('linked guild chat carries raids and answers to the bot', async () => {
  reset();
  const [dev, raider] = [await login('Geto Pod'), await login('Tom Ash')];
  pass([dev, raider], 40);
  const said = () => dev.get('(function() local out = table.concat(guildSaid, "\\n") guildSaid = {} return out end)()').split('\n').filter(Boolean);
  const type = (n) => { for (let i = 0; i < n; i++) dev.run('tick(2) if keyDown then keyDown() end'); };
  type(2);
  assert.match(said()[0], /^Mustur: Geto Pod linked Discord \(server time [\d:]+ [AP]M\)$/);
  raider.run('tick(2) keyDown() guildSaid = {}');
  dev.run(MOLTEN.replace('note = ""', 'note = "Bring fire resist - be early"'));
  assert.deepEqual(said(), []);
  type(1);
  const [first] = said();
  assert.match(first, /^Mustur: Geto Pod planned Molten Core on \w+, \w+ \d+ at [\d:]+ [AP]M - Bring fire resist - be early$/);
  pass([dev, raider], 4);
  raider.run('M.setAnswer(find("Molten Core"), "Tom Ash", "in", 72)');
  pass([dev, raider], 4);
  type(3);
  assert.deepEqual(said(), []);
  raider.run('tick(2) keyDown() keyDown()');
  const second = [raider.get('guildSaid[1]')];
  assert.equal(raider.get('#guildSaid'), 1);
  assert.match(second[0], /^Mustur: Tom Ash is in for Molten Core on \w+, \w+ \d+ at [\d:]+ [AP]M \(Fire Mage\)$/);
  assert.ok(dev.get(`filter(nil, nil, ${JSON.stringify(second[0])})`));
  dev.run(`fire("CHAT_MSG_GUILD", ${JSON.stringify(second[0])}, "Tom Ash", "", "", "", "", 0, 0, "", 0, 1, "TomAsh")
    local chat, t = CommunitiesFrame.Chat, GetServerTime()
    chat:AddMessage("[Tom Ash]: |Kx1|k", t, "TomAsh") chat:AddMessage("[Tom Ash]: |Kx2|k", t - 5, "TomAsh") chat:AddMessage("[Mira Vale]: |Kx3|k", t, "MiraVale") tick(1)`);
  assert.equal(dev.get('guildWindow[1][1] .. guildWindow[2][1] .. #guildWindow'), '[Tom Ash]: |Kx2|k[Mira Vale]: |Kx3|k2');
  assert.ok(!dev.get('filter(nil, nil, "who is in for Molten Core?")'));
  const data = { raids: [], who: {} };
  let id = 0;
  const tell = (text) => read(data, text, '1', String(++id));
  const raidT = dev.get('find("Molten Core").t');
  [first, second[0], first, 'Mustur: hello', 'lol in'].forEach(tell);
  assert.deepEqual(data.raids.map((r) => [r.id, r.title, r.note, r.t - (raidT - (raidT % 60)), r.su['Tom Ash'].spec]), [['1', 'Molten Core', 'Bring fire resist - be early', 0, 'Fire Mage']]);
  dev.run('tick(3) M.saveRaid(find("Molten Core"), { closed = true })');
  type(2);
  assert.deepEqual(said(), []);
  dev.run('M.saveRaid(find("Molten Core"), { note = "bring pots" }) M.saveRaid(find("Molten Core"), { t = find("Molten Core").t + 90000 }) M.saveRaid(find("Molten Core"), { title = "Core run" })');
  pass([dev, raider], 6);
  type(8);
  const moved = said();
  assert.equal(moved.length, 1);
  assert.match(moved[0], /^Mustur: Geto Pod changed Molten Core on .+ to Core run on .+ - bring pots$/);
  moved.forEach(tell);
  assert.deepEqual(data.raids.map((r) => [r.id, r.title, r.note, r.t - (raidT - (raidT % 60)), r.su['Tom Ash'].st]), [['1', 'Core run', 'bring pots', 90000, 'in']]);
  dev.run('M.saveRaid(find("Core run"), { note = "" })');
  type(8);
  const [noted] = said();
  assert.match(noted, /^Mustur: Geto Pod removed the note for Core run on .+ [AP]M$/);
  tell(noted);
  assert.equal(data.raids[0].note, '');
  assert.ok([...moved, noted].every((text) => dev.get(`filter(nil, nil, ${JSON.stringify(text)})`)));
  dev.run('M.saveRaid(find("Core run"), { del = true, su = {}, gr = {} })');
  type(8);
  const off = said();
  assert.match(off[0], /^Mustur: Geto Pod called off Core run on /);
  off.forEach(tell);
  assert.equal(data.raids.length, 0);
  dev.run(MOLTEN + ' M.saveRaid(find("Molten Core"), { del = true, su = {}, gr = {} })');
  type(8);
  assert.deepEqual(said(), []);
  calm([dev, raider]);
});

test('nobody signs up before their Discord is linked, and a word from Discord proves it', async () => {
  const [dev, raider] = [await login('Geto Pod'), await login('Tom Ash', 0, false)];
  pass([dev, raider], 40);
  dev.run(MOLTEN);
  pass([dev, raider], 4);
  raider.run('M.answerRaid(find("Molten Core"), "in", 72)');
  assert.ok(raider.get('find("Molten Core").su["Tom Ash"] == nil'));
  dev.run('M.openRaids() tick(5) M.drag("Tom Ash") for i, g in ipairs(M.groups()) do g.over = i == 2 end M.drop()');
  assert.ok(dev.get('find("Molten Core").su["Tom Ash"] == nil'));
  const hear = (p, guid, from) => p.run(`fire("CHAT_MSG_GUILD", "|Kx2|k", "x", "", "", "", "", 0, 0, "", 0, 1, "", 0, false, false, false, false, { fromDiscord = ${from}, lastOnlineGUID = "${guid}" })`);
  hear(raider, 'SomeoneElse', true);
  hear(raider, 'TomAsh', false);
  raider.run('M.answerRaid(find("Molten Core"), "in", 72)');
  assert.ok(raider.get('find("Molten Core").su["Tom Ash"] == nil'));
  assert.match(raider.get('MusturDB.code'), /^mustur-[a-z0-9]{4}$/);
  hear(raider, 'TomAsh', true);
  pass([dev, raider], 6);
  raider.run('muted = true keyDown() muted = false tick(5) keyDown()');
  assert.equal(raider.get('#guildSaid'), 0);
  raider.run('tick(6) keyDown()');
  assert.match(raider.get('guildSaid[1]'), /^Mustur: Tom Ash linked Discord \(server time [\d:]+ [AP]M\)$/);
  const data = { raids: [], who: {} };
  read(data, raider.get('guildSaid[1]'), '2', '1');
  assert.equal(data.who['Tom Ash'], '2');
  raider.run('M.answerRaid(find("Molten Core"), "in", 72)');
  pass([dev, raider], 4);
  assert.equal(dev.get('find("Molten Core").su["Tom Ash"].st'), 'in');
  assert.ok(dev.get('M.db().linked["Tom Ash"]'));
  calm([dev, raider]);
});

test('guild masters get the setup link once', async () => {
  const master = await login('Guild Master');
  master.run('tick(20) IsGuildLeader = function() return true end M.openRaids()');
  assert.ok(master.get('M.db().guided'));
  master.run('SlashCmdList.MUSTUR("setup")');
  calm([master]);
});

test('the bot learns the server time zone from the game', () => {
  const sent = Date.UTC(2027, 0, 15, 1, 28);
  const id = String((BigInt(sent) - 1420070400000n) << 22n);
  const data = { raids: [], who: {} };
  read(data, 'Mustur: Tom Ash linked Discord (server time 8:29 PM)', '2', id);
  assert.equal(data.zone, 'America/New_York');
  read(data, 'Mustur: Mira Vale linked Discord (server time 5:28 PM)', '3', id);
  assert.equal(data.zone, 'America/Los_Angeles');
  const year = new Date().getFullYear() + 1;
  const day = new Date(Date.UTC(year, 6, 9, 12)).toLocaleString('en-US', { weekday: 'short', timeZone: 'UTC' });
  read(data, `Mustur: Geto Pod planned Onyxia on ${day}, Jul 9 at 8:30 PM`, '1', '5');
  assert.equal(data.raids[0].t * 1000, Date.UTC(year, 6, 10, 3, 30));
});

test('the bot passes raids and signups to Raid-Helper and phones, once each', async () => {
  reset();
  const t = Math.floor(NOW / 1800) * 1800 + 2 * DAY;
  const on = (time) => new Date(time * 1000).toLocaleString('en-US', { timeZone: 'America/Los_Angeles', weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).replace(/\s/g, ' ').replace(/, (?=\d+:)/, ' at ').replace(':00', '');
  const chat = [
    { id: '100', content: 'anyone for UBRS?', author: { id: '1' } },
    { id: '110', content: `Mustur: Geto Pod planned Onyxia on ${on(t)}`, author: { id: '1' } },
    { id: '120', content: `Mustur: Tom Ash is in for Onyxia on ${on(t)} (Fire Mage)`, author: { id: '2' } },
  ];
  const BASE = (BigInt(Date.now() + 60000) - 1420070400000n) << 22n;
  const clock = (zone) => new Date(Date.now() + 60000).toLocaleString('en-US', { timeZone: zone, hour: 'numeric', minute: '2-digit' }).replace(/\s/g, ' ').replace(':00', '');
  const linked = (name) => `Mustur: ${name} linked Discord (server time ${clock('America/Los_Angeles')})`;
  chat.unshift({ id: '101', content: linked('Tom Ash'), author: { id: '2' } });
  chat.push({ id: '121', content: 'Mustur-7kq2', author: { id: '2' }, application_id: undefined });
  const signups = [];
  const asked = [];
  const cleared = [];
  let down = false;
  const world = { apps: { good: { id: '5', flags: 0 }, fresh: { id: '5', flags: 1 << 19 }, thief: { id: '6', flags: 0 } }, servers: [], channels: [{ id: '3', name: 'general', type: 0 }], did: [], raidHelper: false };
  globalThis.fetch = async (url, { method = 'GET', body, headers } = {}) => {
    const reply = (value, status = 200) => new Response(JSON.stringify(value), { status });
    url = String(url);
    if (url.startsWith('https://ntfy.sh')) return calls.push(body ? JSON.parse(body) : url), reply({});
    if (url.endsWith('/bulk-delete')) return cleared.push(...JSON.parse(body).messages), new Response(null, { status: 204 });
    if (method === 'DELETE' && url.includes('discord.com')) return cleared.push(url.split('/').at(-1)), new Response(null, { status: 204 });
    if (url.includes('/messages?')) return down ? reply({}, 500) : reply(chat.map((m) => ({ application_id: '1384671873593512078', ...m, id: String(BASE + BigInt(m.id)) })).filter((m) => BigInt(m.id) > BigInt(new URL(url).searchParams.get('after'))).reverse());
    if (url.endsWith('/logo.png')) return new Response('png');
    if (url.includes('discord.com')) {
      const at = url.split('/api/v10')[1];
      const token = headers.authorization.slice(4);
      if (!world.apps[token]) return reply({}, 401);
      const data = body && JSON.parse(body);
      if (method !== 'GET') world.did.push([method, at, data]);
      if (at === '/applications/@me') {
        if (data) world.apps[token].flags = data.flags;
        return reply(world.apps[token]);
      }
      if (at === '/users/@me') return reply({});
      if (at === '/users/@me/guilds') return reply(world.servers);
      if (at === '/guilds/9') return reply({ owner_id: '77' });
      if (at === '/guilds/9/members/579155972115660803') return world.raidHelper ? reply({}) : reply({}, 404);
      if (at === '/guilds/9/channels' && data) return world.channels.push({ id: '8', ...data }), reply(world.channels.at(-1));
      if (at === '/guilds/9/channels') return reply(world.channels);
    }
    const path = url.split('/api/v4')[1];
    if (down) return reply({ reason: 'down' }, 500);
    if (headers.authorization !== 'good') return reply({ reason: 'bad key' }, 401);
    if (method === 'GET' && path.startsWith('/servers')) return reply({ postedEvents: [] });
    if (method === 'GET') return reply({ id: '555', signUps: signups });
    const data = body && JSON.parse(body);
    asked.push([method, path, data?.className || data?.date || data?.startTime]);
    if (method === 'POST' && path.endsWith('/signups')) signups.push({ id: 9, userId: data.userId });
    if (method === 'DELETE' && path.includes('/signups/')) signups.pop();
    return reply({ status: 'ok', event: { id: '555' } });
  };
  const setup = async (form) => (await POST(new Request('http://x/api', { method: 'POST', body: JSON.stringify(form) }))).json();
  const go = () => tick(job);
  const first = await (await GET()).json();
  assert.deepEqual(first, { mustur: JSON.parse(readFileSync(new URL('./version.json', import.meta.url))).version, ready: false });
  assert.match((await setup({ token: 'bad' })).error, /token/);
  assert.match((await setup({ token: 'good' })).invite, /client_id=5&scope=bot&permissions=\d+$/);
  assert.equal(world.apps.good.flags, 1 << 19);
  assert.equal(world.did.at(-1)[2].username, 'Mustur');
  assert.match((await setup({ token: 'thief' })).error, /another bot/);
  world.servers = [{ id: '9', name: 'Guild', permissions: '1024' }];
  assert.equal((await setup({ token: 'good' })).missing, 'Guild');
  world.servers = [{ id: '9', name: 'Guild', permissions: String(1n << 4n | 1n << 10n | 1n << 11n | 1n << 13n | 1n << 14n | 1n << 16n) }];
  const early = await setup({ token: 'good' });
  assert.deepEqual([early.server, early.chat, job], ['Guild', undefined, undefined]);
  world.channels.push({ id: '7', name: 'guild-chat', type: 0, linked_lobby: { application_id: '1384671873593512078' } });
  assert.equal((await setup({ token: 'good' })).chat, 'guild-chat');
  assert.equal(job.chat, '7');
  assert.match((await setup({ token: 'good', helper: 'good' })).error, /isn't in this Discord/);
  world.raidHelper = true;
  assert.match((await setup({ token: 'good', helper: 'bad' })).error, /bad key/);
  const ready = await setup({ token: 'fresh', helper: ' good ' });
  assert.equal(ready.helper, 'mustur');
  assert.match(ready.alerts, /^mustur-test-guild-\w{4}$/);
  assert.equal(job.token, 'fresh');
  assert.deepEqual(world.did.at(-1)[2].permission_overwrites.map((o) => [o.id, !!o.deny]), [['9', true], ['5', false], ['579155972115660803', false]]);
  const before = job;
  assert.deepEqual(await setup({ token: 'fresh' }), ready);
  assert.equal(job, before);
  assert.ok(!JSON.stringify(ready).includes('fresh'));
  assert.equal(JSON.parse(saved.text).topic, ready.alerts);
  const old = job;
  process.env.VERCEL_DEPLOYMENT_ID = 'newer';
  assert.equal((await (await GET()).json()).ready, true);
  assert.ok(job.run > old.run);
  const kept = job;
  job = undefined;
  await tick(old);
  assert.equal(job, undefined);
  job = kept;
  down = true;
  await go();
  assert.deepEqual(asked, []);
  down = false;
  await go();
  const tag = saved.tag;
  await go();
  chat.push({ id: '125', content: 'lol nice', author: { id: '1' } });
  await go();
  assert.equal(saved.tag, tag);
  assert.deepEqual(asked.splice(0), [['POST', '/servers/9/channels/8/event', String(t)], ['POST', '/events/555/signups', 'Mage']]);
  assert.deepEqual(calls.splice(0).filter((c) => !c.delay).map((c) => c.title), ['New raid: Onyxia']);
  chat.push({ id: '130', content: `Mustur: Tom Ash will be late for Onyxia on ${on(t)} (Fire Mage)`, author: { id: '2' } });
  chat.push({ id: '140', content: `Mustur: Geto Pod changed Onyxia on ${on(t)} to Onyxia on ${on(t + 3600)}`, author: { id: '1' } });
  await go();
  assert.deepEqual(asked.splice(0), [['PATCH', '/events/555', t + 3600], ['PATCH', '/events/555/signups/9', 'Late']]);
  chat.push({ id: '141', content: `Mustur: Mira Vale is in for Onyxia on ${on(t + 3600)} (Holy Priest)`, author: { id: '1' } });
  await go();
  assert.deepEqual(asked, []);
  chat.push({ id: '142', content: linked('Mira Vale'), author: { id: '3' } });
  chat.push({ id: '143', content: linked('Tom Ash'), author: { id: '66' }, application_id: 'typed' });
  await go();
  assert.deepEqual(asked.splice(0), [['POST', '/events/555/signups', 'Priest']]);
  signups.pop();
  chat.push({ id: '150', content: `Mustur: Tom Ash took back their answer for Onyxia on ${on(t + 3600)}`, author: { id: '2' } });
  await go();
  assert.deepEqual(asked.splice(0).map((a) => a[0]), ['DELETE']);
  chat.push({ id: '160', content: `Mustur: Geto Pod called off Onyxia on ${on(t + 3600)}`, author: { id: '1' } });
  await go();
  await go();
  assert.deepEqual(asked, [['DELETE', '/events/555', undefined]]);
  assert.deepEqual(cleared.map((id) => String(BigInt(id) - BASE)), ['101', '110', '120', '121', '130', '140', '141', '142', '150', '160']);
  assert.deepEqual(calls.filter((c) => c.title && !c.delay).map((c) => c.title), ['Onyxia moved', 'Onyxia is called off']);
});
