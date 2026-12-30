# Mustur

Raid signups inside the World of Warcraft: Forever guild window, connected to Discord and Raid-Helper.

**[mustur.vercel.app](https://mustur.vercel.app)** has the download and the guild setup.

## How it works

1. Raids and signups happen in the addon. It writes them to guild chat in plain words.
2. WoW's own Discord link copies guild chat to your Discord channel.
3. Your guild's copy of Mustur reads those lines once a minute, updates Raid-Helper, sends phone alerts, and deletes the lines.

Each guild runs its own copy with its own Discord bot, so its chat and keys stay with that guild.

## What's here

| | |
|---|---|
| `Mustur/` | The addon |
| `bot.js`, `setup.html` | What each guild's copy runs |
| `copy/` | What Vercel clones when a guild makes its copy |
| `site.html` | mustur.vercel.app |
| `test.js` | `npm install && npm test` |

MIT licensed. Not affiliated with Blizzard Entertainment, Discord or Raid-Helper.
