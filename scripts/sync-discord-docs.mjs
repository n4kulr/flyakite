#!/usr/bin/env node
/**
 * Syncs repository Markdown docs into organized channels in the flyakite Discord server.
 * Reads DISCORD_TOKEN and DISCORD_GUILD_ID from process.env or local .mcp.json (gitignored).
 *
 * Usage:
 *   node scripts/sync-discord-docs.mjs          # sync DOCS channels + ensure BUILD channels exist
 *   node scripts/sync-discord-docs.mjs --reset-build  # also re-seed BUILD channel pinned intros
 */

import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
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
 * Convert Notion/GFM markdown into clean Discord-friendly markdown:
 * - Unwrap <callout ...> blocks into blockquotes
 * - Convert GFM pipe tables into scannable bullet lists (Discord does not render pipe tables)
 * - Clean [[WikiLinks]] into bold channel references
 */
function formatForDiscord(raw) {
	let md = raw.replace(/\r\n/g, "\n");

	// Unwrap Notion callouts
	md = md.replace(/<callout[^>]*icon="([^"]*)"[^>]*>\n?([\s\S]*?)\n?<\/callout>/g, (_, icon, body) => {
		const lines = body
			.trim()
			.split("\n")
			.map((l) => `> ${l}`)
			.join("\n");
		return `> ${icon} ${lines.replace(/^> /, "")}`;
	});
	md = md.replace(/<callout[^>]*>\n?([\s\S]*?)\n?<\/callout>/g, (_, body) =>
		body
			.trim()
			.split("\n")
			.map((l) => `> ${l}`)
			.join("\n")
	);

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

	// Keep category order clean: ONBOARDING (0) -> DOCS (1) -> BUILD (2)
	await discord("PATCH", `/guilds/${guildId}/channels`, [
		{ id: onboardingCat.id, position: 0 },
		{ id: docsCat.id, position: 1 },
		{ id: buildCat.id, position: 2 },
	]);
	await sleep(400);

	const onboardingChannels = [
		{
			name: "start-here",
			topic: "Welcome to flyakite — 60-second overview, channel map, and pre-Day-0 decisions",
			messages: [
				"## 🪁 Welcome to `flyakite`\n> Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**\n\n**How this server works (replaces Notion):**\n- **GitHub (`https://github.com/n4kulr/flyakite`)** is the single source of truth for all code and `.md` docs.\n- **`ONBOARDING`** — Start here! Complete your OS checklist (`#setup-zatch` or `#setup-kaif`) before Day 0.\n- **`DOCS`** — Read-only mirror of the repo's `.md` files (`#hub-decisions`, `#game-plan`, `#monetization`, `#studio-guide`, `#setup-guide`, `#archive`).\n- **`BUILD`** — Daily coordination (`#dev-sync`), Day 0–7 checklist (`#sprint-board`), art/UI drops (`#art-and-ui`), and live commits (`#github-feed`).",
				"### Ownership Split\n- **Zatch (macOS):** Systems, Pech PvP, networking, saving, security, store backend/analytics, **all 3D** (Sculta `.glb` → Roblox Studio).\n- **Kaif (Windows):** **All UI** (8 launch screens, reveal feel, mobile thumb zones, retention/co-op UX) + **all 2D art** (50+ kite skins on flat UV PNG, 5 thumbnails, icon, pass icons).\n\n### 3 Quick Decisions to Lock in `#dev-sync` Before Day 0\n1. **Final game title:** *Kite Heist!* vs. *Kite Catch & Cut!* vs. *Fly a Kite For Animals* *(dropping Kite Fight due to 2.7M-visit collision)*.\n2. **Kaif's UI stack & Studio workflow:** Coding UI (e.g. Fusion via Rojo) vs. building visually inside Studio `StarterGui`?\n3. **Launch target:** ~Dec 17 soft launch (PvE fallback if Pech isn't ready Day 4) vs. waiting for Pech.\n*(Already agreed: Paid `2× Luck` 149 R$ gated Dev Product + `Ascend` + `Aurora` ship First Saturday.)*",
			],
		},
		{
			name: "setup-zatch",
			topic: "Must-do macOS setup checklist for Zatch (Systems + all 3D)",
			messages: [
				"## 💻 Zatch — Must-Do Setup Checklist (macOS)\n**Already done ✅**\n- ✅ GitHub repo connected (`https://github.com/n4kulr/flyakite`) + `.gitattributes` (LF line endings) + `.mcp.json` gitignored\n- ✅ Sculta CLI (`npx -y sculta-3d`) + `.agents/skills/sculta/SKILL.md` installed\n- ✅ Discord MCP (`@quadslab.io/discord-mcp`) + `scripts/sync-discord-docs.mjs` live\n- ✅ Scaffold bugs fixed (`Types.luau`, `wally.toml`, deterministic boot order, `default.project.json`)",
				"**Must do before Day 0 ⬜**\n1. **Fix Sculta MCP scope** (so Claude Code sees it inside `flyakite` and all repos):\n```sh\nclaude mcp add --scope user sculta -- npx -y -p sculta-3d sculta-mcp\n```\n2. **Install Roblox CLI toolchain** inside `/Users/nakul/dev/flyakite`:\n```sh\ncd /Users/nakul/dev/flyakite && rokit install\n```\n   Then install the **Rojo 7** plugin inside Roblox Studio.\n3. **Enable built-in Roblox Studio MCP:** Open a place in Studio → **Assistant** (top-right) → `⋯` → **Manage MCP Servers** → **Enable Studio as MCP server** → **Quick connect** (Claude Code / Antigravity / Cursor) → fully quit & reopen your AI client.\n4. **Enable Studio mobile testing beta:** **File → Beta Features → New Device Simulator** (includes Network Simulator for 180 ms mobile Pech lag) → restart Studio.",
				"5. **Create the Roblox Group & Places (Critical):**\n   - Ensure Group Owner has **2FA + Government ID Verification** (needed for Audience Expansion, Rewarded Video, and Kids & Select).\n   - Create **1 Group (`100 R$`)** → add Kaif with **Developer** permissions (`Playtest`, `Edit`, `Publish`, `Manage share links`).\n   - Publish **separate Experiences (Universes)** under the Group:\n     - `DEV - KiteGame` (Team Create **ON**, `Enable Studio Access to API Services` = **ON**)\n     - `USER - Zatch` & `USER - Kaif` (personal copies via **File → Publish As** — run `rojo serve` here, **never** two people running `rojo serve` into live `DEV`!)\n     - `PROD - KiteGame` (`Enable Studio Access to API Services` = **OFF**)\n6. **Add Kaif to GitHub + wire `#github-feed`:**\n   - Invite Kaif as collaborator at `https://github.com/n4kulr/flyakite/settings/access`.\n   - Follow the 60-second webhook steps in `#github-feed`.\n\n**Golden rules:** Never let Studio MCP edit Rojo-managed scripts (`Server/`, `Shared/`, `Client/`). Upload all Sculta meshes & the 4 R15 animations to the **Group**, not your personal account.",
			],
		},
		{
			name: "setup-kaif",
			topic: "Must-do Windows setup checklist for Kaif (All UI + All 2D Art)",
			messages: [
				"## 🖥️ Kaif — Must-Do Setup Checklist (Windows)\nYou **do NOT** need Blender, Sculta, or Discord MCP—Zatch owns all 3D and Discord syncing. Here is everything you need to get rolling in ~10 minutes:\n\n**1. Repo & Access ⬜**\n- Accept the GitHub collaborator invite to `https://github.com/n4kulr/flyakite`.\n- Clone the repo (Git for Windows):\n```powershell\ngit clone https://github.com/n4kulr/flyakite.git\ncd flyakite\n```\n- Accept the **Roblox Group** invite (Developer role) once Zatch sends it.",
				"**2. Tell us your UI stack in `#dev-sync` ⬜**\n- Let Zatch know which UI tools you prefer (Claude Design? VS Code? Native Roblox Studio UI? Fusion vs. your current library?) and whether you'll sync code via **Rojo** or build UI visually inside Studio's `StarterGui`.\n- *(Either works cleanly! `default.project.json` protects `StarterGui`, so Rojo will never wipe Studio-built UI.)*\n\n**3. Roblox Studio Setup (Latest version) ⬜**\n- **Enable built-in Studio MCP** (if using Claude / Cursor / VS Code / Antigravity with Studio): open a place → **Assistant** (top-right) → `⋯` → **Manage MCP Servers** → **Enable Studio as MCP server** → **Quick connect** (Windows binary: `%LOCALAPPDATA%\\Roblox\\mcp.bat`) → fully quit & restart your AI client.\n- **Enable mobile preview beta:** **File → Beta Features → New Device Simulator** → restart Studio (use 6.1\" phone + Entry-Level Android in Landscape to check thumb zones, safe areas, ≥44 px buttons, and ≥80×80 px Pech buttons).",
				"**4. Only if you're coding UI via Rojo (`src/`) ⬜**\n- Install **Rokit** in PowerShell, then install the pinned toolchain (`rojo`, `stylua`, `selene`, `wally`):\n```powershell\nirm https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | iex\ncd flyakite\nrokit install\n```\n- Install the **Rojo 7** plugin in Roblox Studio.\n- Before pushing code: run `stylua --check src` and `selene src`.\n\n**5. Quick Reading (10 min) ⬜**\n- `#hub-decisions` (2 min) · `#game-plan` (§2 Juice, §3 FTUE, §8 UI, §10 Schedule) · `#monetization` (§1–3 — shows how our store stacks 4×–7× on top of Creator Rewards without hurting it).\n\n**Golden rules (Mac + Windows safety):**\n- **Never run `rojo serve` into the live `DEV` Team Create session** at the same time as Zatch—use your personal `USER - Kaif` place for `rojo serve`, and use `DEV` for visual Studio UI / Team Test / thumbnails.\n- **No symlinks** in Git, and **never commit** `.env` or `.mcp.json`.\n- Full reference anytime: `#setup-guide` & `#studio-guide`.",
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
				"## 🛠️ Dev Sync — Kickoff Checklist\nUse this channel for quick daily check-ins, handoffs, and blockers.\n\n**Before Day 0 starts, let's lock 4 quick calls (see `#hub-decisions`):**\n- **1. Game name:** *Kite Heist!* vs. *Kite Catch & Cut!* vs. *Fly a Kite For Animals*\n- **2. Kaif's UI stack & Studio sync:** Claude Design / VS Code / Studio UI? Rojo vs. building visually in `StarterGui`?\n- **3. Launch date:** ~Dec 17 soft launch (PvE fallback if Pech isn't ready Day 4) vs. wait for Pech\n- **4. Roblox Group:** Create the shared Group so both of us get `DEV` + personal `USER` places.",
			],
		},
		{
			name: "sprint-board",
			topic: "Day 0 → Week 2 milestones — react ✅ when done or open a thread per day",
			seed: [
				"## 📋 7-Day Sprint Board (v4.3)\nOpen a thread on any day below for subtasks, or react ✅ when done.\n\n**Day 0 — Setup & Contracts**\n- **Zatch:** Git + `.gitattributes` ✅ · `rokit install` · Group + `DEV`/`USER`/`PROD` places · `Config.luau` + `Types.luau` v4.3 · `scripts/verify.luau`\n- **Kaif:** Confirm UI stack & Studio connection · mobile-first wireframes for 8 launch screens\n- **Done when:** CI green on Mac + Windows",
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
