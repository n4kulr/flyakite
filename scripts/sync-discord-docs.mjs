#!/usr/bin/env node
/**
 * Syncs repository Markdown docs into organized channels in the flyakite Discord server.
 * Reads DISCORD_TOKEN and DISCORD_GUILD_ID from process.env or local .mcp.json (gitignored).
 *
 * Usage:
 *   node scripts/sync-discord-docs.mjs                   # sync ONBOARDING + DOCS + ensure BUILD exists
 *   node scripts/sync-discord-docs.mjs --only=onboarding # sync ONBOARDING category only
 *   node scripts/sync-discord-docs.mjs --only=docs       # sync DOCS category only
 *   node scripts/sync-discord-docs.mjs --only=build      # ensure BUILD category only
 *   node scripts/sync-discord-docs.mjs --reset-build     # re-seed BUILD channel intros
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const API = "https://discord.com/api/v10";
const MAX_LEN = 1900;
const RESET_BUILD = process.argv.includes("--reset-build");
const ONLY_ARG = process.argv.find((a) => a.startsWith("--only="))?.split("=")[1] ?? null;

function loadCreds() {
	let token = process.env.DISCORD_TOKEN;
	let guildId = process.env.DISCORD_GUILD_ID;
	const mcpPath = path.join(ROOT, ".mcp.json");
	if ((!token || !guildId) && fs.existsSync(mcpPath)) {
		const mcp = JSON.parse(fs.readFileSync(mcpPath, "utf8"));
		const env = mcp?.mcpServers?.discord?.env ?? {};
		token = token || env.DISCORD_TOKEN;
		guildId = guildId || env.DISCORD_GUILD_ID;
	}
	if (!token || !guildId) {
		throw new Error("Missing DISCORD_TOKEN or DISCORD_GUILD_ID (set env vars or configure .mcp.json).");
	}
	return { token, guildId };
}

const { token, guildId } = loadCreds();

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function discord(method, endpoint, body) {
	while (true) {
		const res = await fetch(`${API}${endpoint}`, {
			method,
			headers: {
				Authorization: `Bot ${token}`,
				"Content-Type": "application/json",
			},
			body: body ? JSON.stringify(body) : undefined,
		});
		if (res.status === 429) {
			const data = await res.json().catch(() => ({}));
			const waitMs = Math.ceil(((data.retry_after ?? 1.5) + 0.25) * 1000);
			await sleep(waitMs);
			continue;
		}
		if (res.status === 204) return null;
		const text = await res.text();
		if (!res.ok) {
			throw new Error(`Discord ${method} ${endpoint} failed (${res.status}): ${text}`);
		}
		return text ? JSON.parse(text) : null;
	}
}

/**
 * Convert GFM markdown into clean Discord-friendly markdown:
 * - Convert relative doc links into Discord channel pointers
 * - Convert GFM pipe tables into scannable bullet lists (Discord does not render pipe tables)
 */
function formatForDiscord(raw) {
	let md = raw.replace(/\r\n/g, "\n");

	// Convert relative doc links to Discord channel pointers
	md = md
		.replace(/\[SETUP\.md\]\([^)]+\)/g, "`#setup-guide`")
		.replace(/\[GAME-PLAN\.md\]\([^)]+\)/g, "`#game-plan`")
		.replace(/\[MONETIZATION\.md\]\([^)]+\)/g, "`#monetization`")
		.replace(/\[ROBLOX-STUDIO-GUIDE\.md\]\([^)]+\)/g, "`#studio-guide`")
		.replace(/\[ARCHIVE\.md\]\([^)]+\)/g, "`#archive`");

	// Convert Markdown tables (outside code fences) into compact bullet lists
	const lines = md.split("\n");
	const out = [];
	let inCode = false;
	let i = 0;

	while (i < lines.length) {
		const line = lines[i];
		if (line.trim().startsWith("```")) {
			inCode = !inCode;
			out.push(line);
			i++;
			continue;
		}
		if (
			!inCode &&
			line.trim().startsWith("|") &&
			i + 1 < lines.length &&
			/^\|?[\s:-]+\|[\s|:-]+$/.test(lines[i + 1].trim())
		) {
			const splitRow = (r) =>
				r
					.trim()
					.replace(/^\|/, "")
					.replace(/\|$/, "")
					.split("|")
					.map((c) => c.trim());

			const headers = splitRow(line);
			i += 2; // skip header + separator
			while (i < lines.length && lines[i].trim().startsWith("|")) {
				const cells = splitRow(lines[i]);
				const first = cells[0] || "";
				const rest = [];
				for (let c = 1; c < headers.length; c++) {
					const val = cells[c];
					if (val && val !== "—" && val !== "-") {
						rest.push(`**${headers[c]}:** ${val}`);
					}
				}
				if (first && rest.length > 0) {
					out.push(`- **${first.replace(/^\*\*|\*\*$/g, "")}** — ${rest.join(" · ")}`);
				} else if (first) {
					out.push(`- ${first}`);
				}
				i++;
			}
			continue;
		}
		out.push(line);
		i++;
	}

	return out
		.join("\n")
		.replace(/\n{3,}/g, "\n\n")
		.trim();
}

/**
 * Split formatted markdown into chunks <= MAX_LEN, preferring ## section boundaries
 * and never splitting mid-code-block without closing/reopening fences.
 */
function chunkMarkdown(text) {
	// First split into major ## sections (keeping headings attached)
	const sections = [];
	const lines = text.split("\n");
	let buf = [];
	let inCode = false;

	for (const line of lines) {
		if (line.trim().startsWith("```")) inCode = !inCode;
		if (!inCode && /^##\s+/.test(line) && buf.length > 0) {
			sections.push(buf.join("\n").trim());
			buf = [line];
		} else {
			buf.push(line);
		}
	}
	if (buf.length > 0) sections.push(buf.join("\n").trim());

	const chunks = [];
	let current = "";

	const pushPieces = (block) => {
		if (block.length <= MAX_LEN) {
			if (!current) {
				current = block;
			} else if (current.length + 2 + block.length <= MAX_LEN) {
				current += "\n\n" + block;
			} else {
				chunks.push(current);
				current = block;
			}
			return;
		}
		// Flush current before splitting a long section
		if (current) {
			chunks.push(current);
			current = "";
		}
		const bLines = block.split("\n");
		let sub = "";
		let codeLang = null;

		for (const l of bLines) {
			const trimmed = l.trim();
			const isFence = trimmed.startsWith("```");
			const next = sub ? `${sub}\n${l}` : l;
			const reserve = codeLang ? 5 : 0;

			if (next.length + reserve > MAX_LEN && sub) {
				chunks.push(codeLang ? `${sub}\n\`\`\`` : sub);
				sub = codeLang ? `\`\`\`${codeLang}\n${l}` : l;
			} else {
				sub = next;
			}

			if (isFence) {
				codeLang = codeLang === null ? trimmed.slice(3).trim() : null;
			}
		}
		if (sub) {
			chunks.push(codeLang ? `${sub}\n\`\`\`` : sub);
		}
	};

	for (const sec of sections) {
		if (!sec || sec === "---") continue;
		pushPieces(sec.replace(/\n---\n?$/g, "").trim());
	}
	if (current) chunks.push(current);
	return chunks.filter((c) => c.trim().length > 0);
}

async function ensureCategory(channels, name, position) {
	const existing = channels.find((c) => c.type === 4 && c.name.toLowerCase() === name.toLowerCase());
	if (existing) return existing;
	const created = await discord("POST", `/guilds/${guildId}/channels`, {
		name,
		type: 4,
		position,
	});
	channels.push(created);
	console.log(`+ Created category: ${name}`);
	await sleep(400);
	return created;
}

async function ensureTextChannel(channels, name, parentId, topic, position) {
	const existing = channels.find((c) => c.type === 0 && c.name === name);
	if (existing) {
		if (existing.parent_id !== parentId || existing.topic !== topic) {
			await discord("PATCH", `/channels/${existing.id}`, {
				parent_id: parentId,
				topic,
				position,
			});
			await sleep(400);
		}
		return existing;
	}
	const created = await discord("POST", `/guilds/${guildId}/channels`, {
		name,
		type: 0,
		parent_id: parentId,
		topic,
		position,
	});
	channels.push(created);
	console.log(`+ Created channel: #${name}`);
	await sleep(400);
	return created;
}

async function clearBotMessages(channelId, botUserId) {
	const msgs = await discord("GET", `/channels/${channelId}/messages?limit=100`);
	const botMsgs = msgs.filter((m) => m.author?.id === botUserId);
	if (botMsgs.length === 0) return;

	// Bulk delete works for 2..100 messages younger than 14 days
	const twoWeeksAgo = Date.now() - 13.5 * 24 * 60 * 60 * 1000;
	const recent = botMsgs.filter((m) => Number(BigInt(m.id) >> 22n) + 1420070400000 > twoWeeksAgo);
	const older = botMsgs.filter((m) => !recent.includes(m));

	if (recent.length >= 2) {
		await discord("POST", `/channels/${channelId}/messages/bulk-delete`, {
			messages: recent.map((m) => m.id),
		});
		await sleep(600);
	} else if (recent.length === 1) {
		await discord("DELETE", `/channels/${channelId}/messages/${recent[0].id}`);
		await sleep(400);
	}
	for (const m of older) {
		await discord("DELETE", `/channels/${channelId}/messages/${m.id}`);
		await sleep(400);
	}
}

async function postChunks(channelId, chunks) {
	for (const content of chunks) {
		await discord("POST", `/channels/${channelId}/messages`, {
			content,
			flags: 4, // SUPPRESS_EMBEDS so URLs don't spam preview cards
		});
		await sleep(450);
	}
}

async function main() {
	const me = await discord("GET", "/users/@me");
	const channels = await discord("GET", `/guilds/${guildId}/channels`);

	const onboardingCat = await ensureCategory(channels, "ONBOARDING", 0);
	const docsCat = await ensureCategory(channels, "DOCS", 1);
	const buildCat = await ensureCategory(channels, "BUILD", 2);

	// Keep category order clean: ONBOARDING (0) -> DOCS (1) -> BUILD (2) -> Voice Channels (3, if present)
	const categoryOrder = [
		{ id: onboardingCat.id, position: 0 },
		{ id: docsCat.id, position: 1 },
		{ id: buildCat.id, position: 2 },
	];
	const voiceCat = channels.find((c) => c.type === 4 && c.name.toLowerCase() === "voice channels");
	if (voiceCat) {
		categoryOrder.push({ id: voiceCat.id, position: 3 });
	}
	await discord("PATCH", `/guilds/${guildId}/channels`, categoryOrder);
	await sleep(400);

	const onboardingChannels = [
		{
			name: "start-here",
			topic: "Welcome to flyakite — 60-second overview, channel map, and pre-Day-0 decisions",
			messages: [
				"## 🪁 Welcome to `flyakite`\n> Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**\n\n**How this server works (replaces Notion):**\n- **GitHub (`https://github.com/n4kulr/flyakite`)** is the single source of truth for all code and `.md` docs.\n- **`ONBOARDING`** — Start here! Complete your OS checklist (`#setup-zatch` or `#setup-kaif`) before Day 0.\n- **`DOCS`** — Read-only mirror of the repo's `.md` files (`#hub-decisions`, `#game-plan`, `#monetization`, `#studio-guide`, `#setup-guide`, `#archive`).\n- **`BUILD`** — Daily coordination (`#dev-sync`), Day 0–7 checklist (`#sprint-board`), art/UI drops (`#art-and-ui`), and live commits (`#github-feed`).",
				"### Ownership Split\n- **Zatch (macOS):** All code (`src/` via Git + Rojo — systems, Pech PvP, networking, saving, security, store backend/analytics) + **all 3D** (Sculta `.glb` → Roblox Studio).\n- **Kaif (Windows):** **All UI** (Claude Design → Claude Desktop/Code + Studio MCP directly into `DEV - flyakite` `StarterGui` per `#ui-contract` — zero Rojo/Git needed!) + **all 2D art** (50+ kite skins on flat UV PNG, 12 creature icons, 5 thumbnails, game/pass icons — uploaded under **Naeva Studios `4245211`**).\n\n### 2 Quick Decisions Left to Lock in `#dev-sync`\n1. **Final game title:** *Kite Heist!* vs. *Kite Catch & Cut!* vs. *Fly a Kite For Animals* *(dropping Kite Fight due to 2.7M-visit collision)*.\n2. **Launch target:** ~Dec 17 soft launch (PvE fallback if Pech isn't ready Day 4) vs. waiting for Pech.\n*(Already agreed: Kaif = Claude Design + Studio MCP in `StarterGui`; Group = **Naeva Studios `4245211`**; Paid `2× Luck` 149 R$ gated Dev Product + `Ascend` + `Aurora` ship First Saturday.)*",
			],
		},
		{
			name: "setup-zatch",
			topic: "Must-do macOS setup checklist for Zatch (Systems + all 3D)",
			messages: [
				"## 💻 Zatch — Must-Do Setup Checklist (macOS)\n**Already done ✅**\n- ✅ GitHub repo (`https://github.com/n4kulr/flyakite`) + CI (`stylua`, `selene`, `rojo build`, `luau-lsp`) + `AGENTS.md`/`CLAUDE.md`\n- ✅ Local toolchain (`rokit install` + `rojo plugin install`) + Sculta CLI/MCP + `.agents/skills/sculta/SKILL.md`\n- ✅ Built-in Roblox Studio MCP (Antigravity + Claude Desktop + Claude Code) + Discord MCP approved + `#github-feed` webhook live\n- ✅ Roblox Group **Naeva Studios (`4245211`)** ready (Owner meets 2FA + ID-verification requirements; Kaif = Developer role) + 3 experiences (`DEV - flyakite`, `USER - Zatch`, `PROD - flyakite`) published\n- ✅ UI binding contract live in `#ui-contract` (`docs/UI-CONTRACT.md`)",
				"**Remaining before Day 1 ⬜**\n1. **Lock `servePlaceIds` in `default.project.json`:** Paste the Place IDs for `DEV - flyakite` and `USER - Zatch` so `rojo serve` can never touch `PROD - flyakite`.\n2. **Verify `DEV` & `PROD` settings:** `DEV - flyakite` = Team Create **ON**, API Services **ON**, Avatar **R15 Only**; `PROD - flyakite` = API Services **OFF**, Avatar **R15 Only**.\n3. **Day 0 Rojo + Team Create check:** Test `rojo serve` into `DEV - flyakite` once to confirm Team Create script drafts behave cleanly alongside Kaif's `StarterGui` edits.\n\n**Golden rules:** You are the sole Rojo user (`src/`). Never let Studio MCP edit Rojo-managed scripts (`Server/`, `Shared/`, `Client/`). Upload all Sculta meshes & the 4 R15 animations under **Naeva Studios (`4245211`)**. Release to `PROD` via `DEV` → **File → Publish to Roblox As**.",
			],
		},
		{
			name: "setup-kaif",
			topic: "Must-do Windows setup checklist for Kaif (All UI + All 2D Art)",
			messages: [
				"## 🖥️ Kaif — Must-Do Setup Checklist (Windows)\nYou **do NOT** need Git, Rojo, Rokit, Blender, Sculta, or Discord MCP—Zatch handles all code and 3D. Your whole setup takes ~5 minutes:\n\n**1. Open `DEV - flyakite` in Roblox Studio ⬜**\n- You already have the **Developer** role in **Naeva Studios (`4245211`)** ✅\n- Update to the latest Roblox Studio → **Group Experiences → Naeva Studios → `DEV - flyakite`**.\n\n**2. Connect Claude (Desktop or Claude Code) to Roblox Studio MCP ⬜**\n- *(Note: Claude Design itself doesn't connect to Studio MCP—design in Claude Design, then have **Claude Desktop** or **Claude Code** on Windows build it in Studio.)*\n- With `DEV - flyakite` open in Studio: click **Assistant** (top-right) → `⋯` → **Manage MCP Servers** → toggle **Enable Studio as MCP server** ON → **Quick connect** for Claude Desktop / Claude Code (manual Windows fallback: `cmd.exe /c %LOCALAPPDATA%\\Roblox\\mcp.bat`).\n- Fully quit & restart Claude (check Windows system tray) and verify the green connected dot in Studio.",
				"**3. Grab the Copy-Paste Prompt from `#ui-contract` ⬜**\n- Open `#ui-contract` and paste the starter prompt at the start of every UI session—it points Claude straight to `docs/UI-CONTRACT.md` on GitHub and runs an automatic self-check after every build!\n- Preview every screen using **Test → Device Simulator** (already enabled by default — check `6.1\" Phone` & `Entry-level Android` in Landscape, Calibrated Physical Size).\n\n**4. Quick Reading (10 min) ⬜**\n- `#hub-decisions` (2 min) · `#ui-contract` (3 min) · `#game-plan` (how the loop, Pech duels & first 15 min feel) · `#monetization` (how our store stacks 4×–7× on top of Creator Rewards).\n\n**Golden rules (zero clashes with Zatch's code):**\n- **Allowlist:** Your Claude only creates/edits under `StarterGui/*` and `ReplicatedStorage/UI/*` (**zero scripts**, edit existing `ScreenGui`s in place—never destroy & rebuild a root `ScreenGui`).\n- **2D uploads:** Upload kite UV skins, 12 creature icons, pass icons, and thumbnails under Creator = **Naeva Studios (`4245211`)** in Asset Manager.\n- Drop screenshots & art previews in `#art-and-ui` anytime!",
			],
		},
	];

	if (!ONLY_ARG || ONLY_ARG === "onboarding") {
		for (let idx = 0; idx < onboardingChannels.length; idx++) {
			const spec = onboardingChannels[idx];
			const ch = await ensureTextChannel(channels, spec.name, onboardingCat.id, spec.topic, idx);
			await clearBotMessages(ch.id, me.id);
			await postChunks(ch.id, spec.messages);
			console.log(`✓ Synced #${spec.name} (${spec.messages.length} msgs)`);
		}
	}

	const docChannels = [
		{
			name: "hub-decisions",
			topic: "Pitch, current status, open decisions, and Zatch/Kaif ownership (source: docs/discord/hub-decisions.md)",
			file: "docs/discord/hub-decisions.md",
		},
		{
			name: "setup-guide",
			topic: "Plain-English guide to GitHub, Rojo, Team Create, Studio MCP, Sculta & Discord sync (source: docs/discord/setup-guide.md)",
			file: "docs/discord/setup-guide.md",
		},
		{
			name: "game-plan",
			topic: "Human-readable v4.3 game plan: loop, layers, Pech PvP, retention & 7-day schedule (source: docs/discord/game-plan.md)",
			file: "docs/discord/game-plan.md",
		},
		{
			name: "ui-contract",
			topic: "Kaif Claude Design + Studio MCP UI contract, copy-paste prompt, exact ScreenGui rules (source: docs/discord/ui-contract.md)",
			file: "docs/discord/ui-contract.md",
		},
		{
			name: "monetization",
			topic: "How sales stack with Creator Rewards, 10 store rules, launch store & live-ops (source: docs/discord/monetization.md)",
			file: "docs/discord/monetization.md",
		},
		{
			name: "studio-guide",
			topic: "Practical Roblox Studio cheat sheet: folders, MCP + Rojo, Sculta .glb, playtesting (source: docs/discord/studio-guide.md)",
			file: "docs/discord/studio-guide.md",
		},
		{
			name: "archive",
			topic: "Why we made our biggest design calls (source: docs/discord/archive.md)",
			file: "docs/discord/archive.md",
		},
	];

	if (!ONLY_ARG || ONLY_ARG === "docs") {
		for (let idx = 0; idx < docChannels.length; idx++) {
			const spec = docChannels[idx];
			const ch = await ensureTextChannel(channels, spec.name, docsCat.id, spec.topic, idx);
			const raw = fs.readFileSync(path.join(ROOT, spec.file), "utf8");
			const formatted = formatForDiscord(raw);
			const chunks = chunkMarkdown(formatted);
			await clearBotMessages(ch.id, me.id);
			await postChunks(ch.id, chunks);
			console.log(`✓ Synced #${spec.name} (${chunks.length} msg${chunks.length === 1 ? "" : "s"} from ${spec.file})`);
		}
	}

	const buildChannels = [
		{
			name: "dev-sync",
			topic: "Daily standups, handoffs, blockers, and Zatch/Kaif coordination",
			seed: [
				"## 🛠️ Dev Sync — Kickoff Checklist\nUse this channel for quick daily check-ins, handoffs, and blockers.\n\n**2 quick calls left to lock (see `#hub-decisions`):**\n- **1. Game name:** *Kite Heist!* vs. *Kite Catch & Cut!* vs. *Fly a Kite For Animals*\n- **2. Launch date:** ~Dec 17 soft launch (PvE fallback if Pech isn't ready Day 4) vs. wait for Pech\n*(Already locked ✅: Group **Naeva Studios `4245211`**, 3 places created, Kaif = Claude Design + Studio MCP in `StarterGui` per `#ui-contract`.)*",
			],
		},
		{
			name: "sprint-board",
			topic: "Day 0 → Week 2 milestones — react ✅ when done or open a thread per day",
			seed: [
				"## 📋 7-Day Sprint Board (v4.3)\nOpen a thread on any day below for subtasks, or react ✅ when done.\n\n**Day 0 — Setup & Contracts**\n- **Zatch:** Git + CI (`luau-lsp` strict) ✅ · `rokit install` + `rojo plugin install` ✅ · Naeva Studios (`4245211`) + 3 places ✅ · `Config.luau` + `Registry.luau` · lock `servePlaceIds`\n- **Kaif:** Connect Claude Desktop/Code to Roblox Studio MCP on `DEV - flyakite` · Claude Design wireframes using `#ui-contract`\n- **Done when:** CI green; Rojo + Studio MCP verified cleanly on `DEV - flyakite`",
				"**Day 1 — Flight & Pipeline Trial**\n- **Zatch (systems):** Kinematic flight, `Beam` string, spring camera, gusts, Blink `KiteStates`\n- **Zatch (3D):** 1-creature Sculta `.glb` → Roblox 3D Importer trial (save Import Preset, verify wing pivots)\n- **Kaif:** HUD shell (cash, `$/s`, altitude bar, carry pips, mobile thumb zones)\n- **Done when:** Flying alone is fun for 10 min",
				"**Day 2 — Sky Layers & Catching**\n- **Zatch (systems):** Layers 1–4, server spawns, server catching, carry/weight sag\n- **Zatch (3D):** Creatures 1–3 (Sculta) + shared kite mesh + flat UV PNG for Kaif\n- **Kaif:** Reveal cards + first 2D kite skins on UV PNG\n- **Done when:** Greed tension felt",
				"**Day 3 — Core PvE Loop & Saving**\n- **Zatch (systems):** Reel, size/mutation rolls, pen + auto-replace overflow, `$/s`, `ProfileStore`, capped Rooftop Vault\n- **Zatch (3D):** Creatures 4–6\n- **Kaif:** Upgrades UI (`+1 String`, Carry, Reel, Pen Slots)\n- **Done when:** PvE loop saves/resumes; Vault capped cleanly",
				"**Day 4 — Pech PvP & Launch Store**\n- **Zatch (systems):** Crossing math, Pech v4 (CLASH, Power Surge sparks, Slack counter + 150 ms lag comp), loot, bots; `MarketplaceService`, client `GetProductInfoAsync`, idempotent `ProcessReceipt`\n- **Zatch (3D):** Creatures 7–9\n- **Kaif:** Shop UI + rooftop contextual offer cards (6 passes + 4 products)\n- **Done when:** 2-client Pech is fair & fun; Studio test purchases work",
				"**Day 5 — Retention, Co-op & Weather**\n- **Zatch (systems):** Sky Squad co-op (no friendly fire, Wingman `+20%`, Invite Friend), 2 weather events (Tailwind + Golden Hour), codes, Group Join reward, `AnalyticsService`\n- **Zatch (3D):** Creatures 10–12 + rooftop kit\n- **Kaif:** 7-Day Streak UI, Sky Bestiary (`n/60`) + live odds `\"Info\"` button\n- **Done when:** All launch systems in",
				"**Day 6 — Juice Pass & Mobile Playtest (PROTECTED)**\n- **Zatch + Kaif:** Every §2 juice row (hitstop, chimes, creaks, reveal teases, CLASH/KAI PO CHE VFX/audio) + mobile 6.1\" Entry-Level Android & 180 ms Network Simulator playtest\n- **Done when:** A 12-year-old on a phone finishes the first 15 min unaided",
				"**Day 7 — Soft Launch**\n- **Zatch:** FTUE polish, live private `AnalyticsService` View Events check, Dynamic Price Check, posed Studio screenshots, full Content Ratings Questionnaire, publish\n- **Kaif:** 5 Thumbnails (`1920×1080`) + `512×512` Icon + Pass/Product icons\n- **1st Saturday:** Ascend + Aurora + Wild Winds + `2× Luck` (149 R$ gated Dev Product) + Quests + Pro Bundle + Cash Packs + Gifting",
			],
		},
		{
			name: "art-and-ui",
			topic: "Drop Sculta 4-view PNGs, Kaif's 2D kite UV skins, thumbnails, icons, and UI screenshots here",
			seed: [
				"## 🎨 Art & UI Drop Zone\n- **Zatch (3D — Sculta):** Drop 4-view `.png` renders of creatures (500–1.5k tris), kite mesh (<250 tris), rooftop kit, and the flat UV PNG template for Kaif.\n- **Kaif (2D & UI):** Drop 2D kite skins (`≤1024px`), UI screen mockups, pass icons (`512×512` circular-safe), game icon (`512×512`), and the 5 launch thumbnails (`1920×1080`).",
			],
		},
		{
			name: "github-feed",
			topic: "Automated GitHub commits, PRs, and CI alerts for n4kulr/flyakite",
			seed: [
				"## 🔗 Connect GitHub Commits Here (60 seconds)\n1. Right-click `#github-feed` → **Edit Channel → Integrations → Webhooks → New Webhook** → **Copy Webhook URL**.\n2. Open `https://github.com/n4kulr/flyakite/settings/hooks/new`.\n3. Paste the URL and append **`/github`** at the very end.\n4. Set **Content type** to **`application/json`** and click **Add webhook**.",
			],
		},
	];

	if (!ONLY_ARG || ONLY_ARG === "build") {
		for (let idx = 0; idx < buildChannels.length; idx++) {
			const spec = buildChannels[idx];
			const ch = await ensureTextChannel(channels, spec.name, buildCat.id, spec.topic, idx);
			const existingMsgs = await discord("GET", `/channels/${ch.id}/messages?limit=5`);
			if (RESET_BUILD) {
				await clearBotMessages(ch.id, me.id);
				await postChunks(ch.id, spec.seed);
				console.log(`✓ Re-seeded #${spec.name}`);
			} else if (existingMsgs.length === 0) {
				await postChunks(ch.id, spec.seed);
				console.log(`✓ Seeded #${spec.name}`);
			} else {
				console.log(`• Kept existing messages in #${spec.name}`);
			}
		}
	}

	console.log("\nDone! Discord server `flyakite` is synced with repo docs.");
}

main().catch((err) => {
	console.error(err);
	process.exit(1);
});
