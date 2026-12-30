import { get, put } from '@vercel/blob';
import { send } from '@vercel/queue';

const VERSION = 1;
const HOME = 'https://mustur.vercel.app';
const FILE = 'mustur.json';
const WOW = '1384671873593512078';
const RAID_HELPER = '579155972115660803';
const PACIFIC = 'America/Los_Angeles';
const ZONES = [PACIFIC, 'America/Denver', 'America/Chicago', 'America/New_York', 'America/Sao_Paulo', 'Europe/London', 'Europe/Paris', 'Europe/Moscow', 'Asia/Taipei', 'Asia/Seoul', 'Australia/Sydney'];
const HOUR = 3600;
const DAY = 86400;
const SAY = { 'is in for': 'in', 'will be late for': 'late', 'is a maybe for': 'maybe', 'is on the bench for': 'bench', "can't make": 'out', 'took back their answer for': 'none' };
const SPECS = {
  'Protection Warrior': ['Tank', 'Protection'], 'Protection Paladin': ['Tank', 'Protection1'], 'Bear Druid': ['Tank', 'Guardian'],
  'Cat Druid': ['Druid', 'Feral'], 'Holy Paladin': ['Paladin', 'Holy1'], 'Shockadin Paladin': ['Paladin', 'Retribution'],
  'Restoration Shaman': ['Shaman', 'Restoration1'], 'Beast Mastery Hunter': ['Hunter', 'Beastmastery'],
};
const ABSENT = { late: 'Late', maybe: 'Tentative', bench: 'Bench', out: 'Absence' };

const now = () => Math.floor(Date.now() / 1000);
const wait = (ms) => new Promise((done) => setTimeout(done, ms));
const json = (data, status = 200) => new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', 'access-control-allow-origin': '*' } });
const when = (t, zone) => new Date(t * 1000).toLocaleString('en-US', { timeZone: zone, weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit', timeZoneName: 'short' });
class Refused extends Error {}

export const file = {
  async read() {
    const blob = await get(FILE, { access: 'private', useCache: false });
    if (blob?.statusCode !== 200) return { data: null, tag: null };
    return { data: await new Response(blob.stream).json(), tag: blob.blob.etag.replace(/^W\//, '') };
  },
  async write(data, tag) {
    const options = { access: 'private', contentType: 'application/json', addRandomSuffix: false };
    try {
      await put(FILE, JSON.stringify(data), { ...options, ...(tag ? { ifMatch: tag } : { allowOverwrite: false }) });
      return true;
    } catch (error) {
      if (/precondition|already exists/i.test(error.name + error.message)) return false;
      throw error;
    }
  },
};

const load = async () => {
  const { data, tag } = await file.read();
  return { data: { raids: [], who: {}, sent: {}, ...data }, tag };
};
async function change(edit) {
  for (let i = 0; i < 7; i++) {
    const { data, tag } = await load();
    edit(data);
    if (await file.write(data, tag)) return data;
    await wait(100 * (i + 1) * Math.random());
  }
  throw new Refused('Too much is happening at once. Try again.');
}

const RAID = '(.+?) on (\\w+, \\w+ \\d+ at [\\d:]+ [AP]M)';
const CODE = /^mustur-[a-z0-9]{4}$/i;
const LINKED = /^Mustur: (.+) linked Discord \(server time (\d+)(?::(\d+))? ([AP])M\)$/;
const PLANNED = new RegExp(`^Mustur: .+? planned ${RAID}(?: - (.*))?$`);
const CHANGED = new RegExp(`^Mustur: .+? changed ${RAID} to ${RAID}(?: - (.*))?$`);
const NOTED = new RegExp(`^Mustur: .+? (?:changed|removed) the note for ${RAID}(?:: (.*))?$`);
const OFF = new RegExp(`^Mustur: .+? called off ${RAID}$`);
const ANSWERED = new RegExp(`^Mustur: (.+?) (${Object.keys(SAY).join('|')}) ${RAID}(?: \\((.+)\\))?$`);
const isOurs = (text) => [LINKED, PLANNED, NOTED, CHANGED, OFF, ANSWERED].some((line) => line.test(text));

const plain = (t, zone) => new Date(t * 1000).toLocaleString('en-US', { timeZone: zone, weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).replace(/\s/g, ' ').replace(/, (?=\d+:)/, ' at ').replace(':00', '');
const offset = (t, zone) => Date.parse(new Date(t * 1000).toLocaleString('en-US', { timeZone: zone }) + ' UTC') / 1000 - Math.floor(t);
function toTime(text, zone) {
  const [, day, hour, minute = '00', half] = text.match(/, (.+) at (\d+)(?::(\d+))? (.+)/);
  const year = new Date().getFullYear();
  for (const y of [year, year + 1, year - 1]) {
    const wall = Date.parse(`${day} ${y} ${hour}:${minute} ${half} UTC`) / 1000;
    for (const guess of [wall - offset(wall, zone), wall - offset(wall - DAY, zone)]) if (plain(guess, zone) === text) return guess;
  }
}
function zoneAt(id, hour, minute, half, old) {
  const sent = Number((BigInt(id) >> 22n) + 1420070400000n) / 1000;
  const clock = ((hour % 12) + (half === 'P' ? 12 : 0)) * 60 + Number(minute || 0);
  const apart = (zone) => Math.abs((((sent + offset(sent, zone)) / 60 - clock + 720) % 1440 + 1440) % 1440 - 720);
  return [old, ...ZONES].find((zone) => zone && apart(zone) < 6) || old;
}
export function read(data, text, author, id) {
  const { raids, who, zone = PACIFIC } = data;
  const exact = (title, when) => raids.find((r) => r.title === title && r.t === toTime(when, zone));
  const find = (title, when) => {
    const same = raids.filter((r) => r.title === title && r.t > now());
    return exact(title, when) || (same.length === 1 ? same[0] : undefined);
  };
  const save = (raid, title, when, note = '') => {
    const t = toTime(when, zone);
    if (!t) return;
    if (raid) Object.assign(raid, { title, t, note });
    else raids.push({ id, title, t, note, su: {} });
  };
  let m;
  if ((m = text.match(LINKED))) {
    who[m[1]] = author;
    data.zone = zoneAt(id, m[2], m[3], m[4], data.zone);
  }
  if ((m = text.match(PLANNED))) save(exact(m[1], m[2]), m[1], m[2], m[3]);
  else if ((m = text.match(NOTED))) save(find(m[1], m[2]), m[1], m[2], m[3]);
  else if ((m = text.match(CHANGED))) save(find(m[1], m[2]) || exact(m[3], m[4]), m[3], m[4], m[5]);
  else if ((m = text.match(OFF))) data.raids = raids.filter((r) => r !== find(m[1], m[2]));
  else if ((m = text.match(ANSWERED))) {
    const raid = find(m[3], m[4]);
    if (raid) raid.su[m[1]] = { st: SAY[m[2]], spec: m[5], t: id };
  }
}

async function ntfy(path, options) {
  for (let i = 0; i < 3; i++) {
    const reply = await fetch('https://ntfy.sh' + path, options);
    if (reply.status !== 429) return reply;
    await wait(1500 * (i + 1));
  }
}
async function phones({ raids, sent, topic, zone = PACIFIC }) {
  const push = (message) => ntfy('', { method: 'POST', body: JSON.stringify({ topic, ...message }) });
  const next = {};
  for (const raid of raids) {
    if (raid.t < now()) continue;
    const was = sent[raid.id];
    if (!was) await push({ title: `New raid: ${raid.title}`, message: [when(raid.t, zone), raid.note].filter(Boolean).join('\n') });
    else if (was.t !== raid.t) await push({ title: `${raid.title} moved`, message: `Now ${when(raid.t, zone)}`, priority: 4 });
    const set = was?.t === raid.t ? was.set : [];
    for (const [kind, before, title, priority] of [['day', DAY, `Tomorrow: ${raid.title}`, 3], ['hour', HOUR, `${raid.title} starts in an hour`, 4]]) {
      const at = raid.t - before;
      const id = `${raid.id}-${kind}`;
      if (!set.includes(kind) && at > now() + 20 && at < now() + 3 * DAY - 300) {
        await push({ title, message: when(raid.t, zone), priority, delay: String(at), sequence_id: id });
        set.push(kind);
      } else if (was?.set.includes(kind) && !set.includes(kind)) await ntfy(`/${topic}/${id}`, { method: 'DELETE' });
    }
    next[raid.id] = { t: raid.t, title: raid.title, set };
  }
  for (const [id, was] of Object.entries(sent)) {
    if (next[id] || was.t < now()) continue;
    await push({ title: `${was.title} is called off`, message: when(was.t, zone), priority: 4 });
    for (const kind of was.set) await ntfy(`/${topic}/${id}-${kind}`, { method: 'DELETE' });
  }
  return next;
}

async function discord(token, path, method, body, again = 3) {
  const reply = await fetch('https://discord.com/api/v10' + path, { method, headers: { authorization: `Bot ${token}`, 'content-type': 'application/json' }, body: body && JSON.stringify(body) });
  if (reply.status === 429 && again) {
    await wait(((await reply.json()).retry_after || 1) * 1000);
    return discord(token, path, method, body, again - 1);
  }
  if (!reply.ok) throw new Error(`Discord: ${reply.status}`);
  return reply.status === 204 ? null : reply.json();
}
async function clear({ token, chat }, ids) {
  const path = `/channels/${chat}/messages`;
  for (let i = 0; i < ids.length; i += 100) {
    const some = ids.slice(i, i + 100);
    await (some.length > 1 ? discord(token, `${path}/bulk-delete`, 'POST', { messages: some }) : discord(token, `${path}/${some[0]}`, 'DELETE'));
  }
}
async function helperCall(helper, method, path, body) {
  const reply = await fetch('https://raid-helper.xyz/api/v4' + path, { method, headers: { authorization: helper.key, 'content-type': 'application/json' }, body: body && JSON.stringify(body) });
  const data = await reply.json().catch(() => ({}));
  if (!reply.ok) throw new Refused(`Raid-Helper: ${data.reason || data.error || data.message || reply.status}`);
  return data;
}

function signup({ st, spec = '' }) {
  if (ABSENT[st]) return { className: ABSENT[st] };
  const [className, specName] = SPECS[spec] || spec.split(' ').reverse();
  return { className, specName };
}

async function mirror(data) {
  const { helper, who } = data;
  if (!helper) return { made: {}, ok: true };
  let ok = true;
  const made = structuredClone(helper.made || {});
  const live = data.raids.filter((r) => r.t > now());
  for (const raid of live) {
    try {
      const was = made[raid.id];
      const key = [raid.t, raid.title, raid.note].join('|');
      if (was?.key !== key) {
        const body = { title: raid.title, description: raid.note || ' ' };
        const done = was ? await helperCall(helper, 'PATCH', `/events/${was.event}`, { ...body, startTime: raid.t, endTime: raid.t }) : await helperCall(helper, 'POST', `/servers/${data.bot.server}/channels/${helper.raids}/event`, { ...body, date: String(raid.t), time: String(raid.t), leaderId: helper.leader, templateId: 'wowclassic' });
        made[raid.id] = { su: {}, ...was, event: was?.event || String(done.event.id), key, t: raid.t };
      }
      const mine = made[raid.id];
      const news = Object.entries(raid.su).filter(([name, a]) => who[name] && mine.su[name] !== a.t);
      const there = news.length ? new Map((await helperCall(helper, 'GET', `/events/${mine.event}`)).signUps.map((s) => [String(s.userId), s])) : null;
      for (const [name, answer] of news) {
        const old = there.get(who[name]);
        const path = `/events/${mine.event}/signups`;
        const next = signup(answer);
        if (answer.st === 'none') old && (await helperCall(helper, 'DELETE', `${path}/${old.id}`));
        else if (!old) await helperCall(helper, 'POST', path, { ...next, userId: who[name], notify: false });
        else if (old.className !== next.className || (next.specName && old.specName !== next.specName)) await helperCall(helper, 'PATCH', `${path}/${old.id}`, next);
        mine.su[name] = answer.t;
      }
    } catch (error) {
      ok = false;
      console.error(raid.id, error.message);
    }
  }
  for (const [id, was] of Object.entries(made)) {
    if (live.some((r) => r.id === id)) continue;
    try {
      if (was.t > now()) await helperCall(helper, 'DELETE', `/events/${was.event}`);
      delete made[id];
    } catch (error) {
      ok = false;
      console.error(id, error.message);
    }
  }
  return { made, ok };
}

async function messages({ token, chat, last }) {
  const news = [];
  for (let page = 0; page < 10; page++) {
    const list = await discord(token, `/channels/${chat}/messages?limit=100&after=${news.at(-1)?.id || last}`);
    news.push(...list.sort((a, b) => (BigInt(a.id) < BigInt(b.id) ? -1 : 1)));
    if (list.length < 100) break;
  }
  return news;
}
async function check(job) {
  const news = await messages(job);
  const last = news.at(-1)?.id || job.last;
  const ours = news.filter((m) => m.application_id === WOW && isOurs(m.content));
  const codes = news.filter((m) => m.application_id !== WOW && CODE.test(m.content.trim()));
  const used = [...ours, ...codes].map((m) => m.id);
  const tidy = () => clear(job, used).catch((error) => console.error('Clearing', error.message));
  if (!ours.length && now() < job.due) {
    await tidy();
    return { ...job, last };
  }
  let { data } = await load();
  if (data.run !== job.run) return null;
  if (ours.length)
    data = await change((next) => {
      for (const m of ours) read(next, m.content, m.author.id, m.id);
      next.raids = next.raids.filter((r) => r.t > now() - 7 * DAY);
      next.bot.last = last;
    });
  await tidy();
  const sent = await phones(structuredClone(data));
  const { made, ok } = await mirror(data);
  if (now() - data.beat > HOUR || JSON.stringify([sent, made]) !== JSON.stringify([data.sent, data.helper?.made || {}]))
    await change((next) => {
      next.beat = now();
      next.sent = sent;
      if (next.helper) next.helper.made = made;
    });
  return { ...job, last, due: now() + (ok ? 3 * HOUR : 300) };
}
export const queue = {
  later: (job) => send('check', job, { delaySeconds: 60, idempotencyKey: `${job.run}-${Math.floor(now() / 60)}` }),
};
export async function tick(job) {
  const next = await check(job).catch((error) => {
    console.error(error.message);
    return job;
  });
  if (next) await queue.later(next);
}
const deployment = () => process.env.VERCEL_DEPLOYMENT_ID || 'here';
async function start() {
  const { bot, run } = await change((data) => {
    data.run = Math.max(Date.now(), (data.run || 0) + 1);
    data.beat = now();
    data.deployment = deployment();
  });
  await queue.later({ run, token: bot.token, chat: bot.chat, last: bot.last, due: 0 });
}
const stopped = (data) => data.bot?.chat && (data.deployment !== deployment() || now() - data.beat > 5 * HOUR);

const seen = { at: 0 };
export async function GET() {
  if (now() - seen.at > 60) {
    const { data } = await load();
    if (stopped(data)) await start();
    Object.assign(seen, { at: now(), ready: !!data.bot?.chat });
  }
  return json({ mustur: VERSION, ready: seen.ready });
}

const NEEDS = 1n << 4n | 1n << 10n | 1n << 11n | 1n << 13n | 1n << 14n | 1n << 16n;
const SEES = String(1 << 10 | 1 << 11 | 1 << 14 | 1 << 16);
const READS = 1 << 18 | 1 << 19;

async function brand(token) {
  const logo = Buffer.from(await (await fetch(`${HOME}/logo.png`)).arrayBuffer()).toString('base64');
  await discord(token, '/users/@me', 'PATCH', { username: 'Mustur', avatar: `data:image/png;base64,${logo}` }, 0);
}

async function setUp({ token, server, chat, helper: key }) {
  const { data } = await load();
  token = String(token || '').trim();
  const app = await discord(token, '/applications/@me').catch(() => {
    throw new Refused("Discord doesn't accept that token. Press Reset Token and copy the new one.");
  });
  if (data.bot && data.bot.app !== app.id) throw new Refused('This Mustur belongs to another bot. Paste the token of the bot you set it up with.');
  if (!(app.flags & READS)) await discord(token, '/applications/@me', 'PATCH', { flags: app.flags | 1 << 19 });
  if (!data.bot) await brand(token).catch((error) => console.error('Branding', error.message));

  const bot = { ...data.bot, app: app.id, token };
  const state = { mustur: VERSION, invite: `https://discord.com/oauth2/authorize?client_id=${app.id}&scope=bot&permissions=${NEEDS}` };
  let helper = data.helper;
  const servers = await discord(token, '/users/@me/guilds');
  const mine = servers.find((s) => s.id === (server || bot.server)) || (servers.length === 1 && servers[0]);
  if (!mine) state.servers = servers.map(({ id, name }) => ({ id, name }));
  else if ((BigInt(mine.permissions) & 8n) === 0n && (BigInt(mine.permissions) & NEEDS) !== NEEDS) state.missing = mine.name;
  else {
    if (bot.server !== mine.id) {
      Object.assign(bot, { server: mine.id, chat: undefined });
      helper = undefined;
    }
    state.server = mine.name;
    const channels = await discord(token, `/guilds/${mine.id}/channels`);
    const linked = channels.filter((c) => c.linked_lobby?.application_id === WOW);
    const found = linked.find((c) => c.id === (chat || bot.chat)) || (linked.length === 1 && linked[0]);
    if (found) {
      if (bot.chat !== found.id) Object.assign(bot, { chat: found.id, last: String((BigInt(Date.now()) - 1420070400000n) << 22n) });
      state.chat = found.name;
    } else if (linked.length) state.chats = linked.map(({ id, name }) => ({ id, name }));
    if (key) {
      const guest = await discord(token, `/guilds/${mine.id}/members/${RAID_HELPER}`).catch(() => null);
      if (!guest) throw new Refused("Raid-Helper isn't in this Discord server yet. Add it first, then try again.");
      const next = { ...helper, key: key.trim(), leader: (await discord(token, `/guilds/${mine.id}`)).owner_id };
      await helperCall(next, 'GET', `/servers/${mine.id}/events`);
      const ours = channels.find((c) => c.id === next.raids) || (await discord(token, `/guilds/${mine.id}/channels`, 'POST', {
        name: 'mustur',
        type: 0,
        topic: 'Raids from Mustur, for officers. Signups happen in the game.',
        permission_overwrites: [
          { id: mine.id, type: 0, deny: SEES },
          { id: app.id, type: 1, allow: SEES },
          { id: RAID_HELPER, type: 1, allow: SEES },
        ],
      }));
      helper = { ...next, raids: ours.id };
    }
    if (helper) state.helper = channels.find((c) => c.id === helper.raids)?.name || 'mustur';
  }
  const place = (process.env.VERCEL_PROJECT_PRODUCTION_URL || 'mustur').split('.')[0];
  const topic = data.topic || `${place}-${Math.random().toString(36).slice(2, 6)}`;
  state.alerts = topic;
  if (JSON.stringify([bot, helper, topic]) !== JSON.stringify([data.bot, data.helper, data.topic])) {
    const next = await change((all) => {
      Object.assign(all, { bot: { ...bot, last: bot.chat === all.bot?.chat ? all.bot?.last : bot.last }, topic });
      if (helper) all.helper = { ...helper, made: all.helper?.made };
      else delete all.helper;
    });
    if (next.bot.chat) await start();
  } else if (stopped(data)) await start();
  seen.at = 0;
  return state;
}

export async function POST(request) {
  try {
    return json(await setUp(await request.json()));
  } catch (error) {
    if (!(error instanceof Refused)) console.error(error);
    return json({ error: error instanceof Refused ? error.message : 'Something went wrong. Try again.' }, 400);
  }
}
