<p align="center">
  <img src="Mimik/Assets.xcassets/AppIcon.appiconset/mimik-256.png" width="128" height="128" alt="Mimik app icon" />
</p>

<h1 align="center">Mimik</h1>

<p align="center"><strong>Open-source native Mac workspace for app strings</strong><br/>Export to every platform, sync with Git, optional local Ollama—not a hosted AI CMS.</p>

<p align="center">
  <a href="#screenshots">Screenshots</a> ·
  <a href="#features">Features</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#alternatives">Alternatives</a> ·
  <a href="docs/CONTRIBUTING.md">Contributing</a>
</p>

---

## About

**Mimik** is a native **macOS** app for managing app strings in one workspace and exporting to each platform’s format:

| Platform | Export |
|----------|--------|
| Android | `strings.xml` |
| iOS | `.strings` |
| Web / React | JSON |

You work in your **default language**, track progress per key, optionally **translate with local [Ollama](https://ollama.com)** (app-wide, temperature 0), and **sync via Git** when you collaborate. Data stays on your Mac—Core Data plus per-workspace files under `~/Documents/Mimik/Workspaces/`.

**Alpha · macOS only.** Early release: main workflows are in place, but UX, edge cases, and file formats will still change. Everything ships from this SwiftUI repo today; Windows/Linux clients are not in progress.

| Stage | Status |
|-------|--------|
| **Now** | Alpha (you are here) |
| **Next** | Beta |
| **Later** | Stable 1.0 |

**Early testers welcome:** [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) · [Issues](https://github.com/mimikapp/mimik-mac/issues) · [Help wanted](.github/ISSUE_TEMPLATE/help_wanted.md)

---

## Screenshots {#screenshots}

<p align="center"><em>Create a workspace — name, description, default language</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/01-create-workspace-screen.png" width="88%" alt="Create workspace screen" />
</p>

<p align="center"><em>Apps — Android, iOS, and web targets in one workspace</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/02-apps-screen.png" width="88%" alt="Workspace apps list" />
</p>

<p align="center"><em>Dashboard — coverage, counts, Git and Translation AI status</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/09-dashboard.png" width="88%" alt="Workspace dashboard" />
</p>

<p align="center"><em>Languages — active locales and default source language</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/03-languages.png" width="88%" alt="Workspace languages" />
</p>

<p align="center"><em>Translations — nested groups and keys with progress</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/04-translations-list.png" width="88%" alt="Translation groups and keys" />
</p>

<p align="center"><em>Search — find keys across the workspace</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/06-search-keys.png" width="88%" alt="Search translation keys" />
</p>

<p align="center"><em>AI translate — proposals with history for a key</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/05-ai-translation-with-history.png" width="88%" alt="AI translation with history" />
</p>

<p align="center"><em>Per-app — include, exclude, and override strings per target</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/12-per-app-translation-customization.png" width="88%" alt="Per-app translation customization" />
</p>

<p align="center"><em>Version control — Git snapshots, sync, and push</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/10-version-control.png" width="88%" alt="Workspace version control" />
</p>

<p align="center"><em>Translation AI — Ollama and cloud providers in Settings</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/07-setup-ai-translation.png" width="88%" alt="Setup Translation AI" />
</p>

<p align="center"><em>Workspace settings — rename, backup export, and delete</em></p>
<p align="center">
  <img src=".github/screenshots/beta-2026-12/11-settings.png" width="88%" alt="Workspace settings" />
</p>

<p align="center"><sub>Full set: <a href=".github/screenshots/beta-2026-12/">beta-2026-12</a> · also on <a href="https://mimikapp.github.io/#screenshots">mimikapp.github.io</a></sub></p>

---

## Features {#features}

- **Workspaces** — create, import, backup (`.mimik.json`), rename in Settings
- **Apps** — multiple targets per workspace; platform-aware export
- **Languages** — catalog + active locales; default drives AI source
- **Translations** — nested groups, keys, completion per key, search
- **Per-app** — exclude keys from an app; override strings when needed
- **Export** — XML, `.strings`, JSON
- **Version control** — init repo, commit snapshots, sync from remote (ID merge), push
- **AI translate** — Ollama or cloud APIs from **Mimik → Settings → Translation AI**; fill missing or bulk-translate groups

**Roadmap toward beta:** harden core flows, more AI providers, review/conflict UX, shared constants—not Windows yet.

---

## Alternatives {#alternatives}

| Tool | Mimik difference |
|------|------------------|
| [Lokalise](https://lokalise.com/), [Phrase](https://phrase.com/), [Crowdin](https://crowdin.com/) | No required SaaS; native Mac; Git-friendly snapshots |
| [POEditor](https://poeditor.com/), [Locize](https://locize.com/) | Offline desk app; multi-platform export in one place |
| Spreadsheets | Structure, exports, VCS, optional local AI |
| Xcode String Catalogs alone | Same workspace covers Android & web |
| [Weblate](https://weblate.org/) | Desktop UX; no server to host |

---

## Quick start {#quick-start}

```bash
git clone https://github.com/mimikapp/mimik-mac.git
cd mimik-mac
open Mimik.xcodeproj
```

Run the **Mimik** scheme (macOS). Requires **Xcode 26+** ([CI](.github/workflows/build.yaml)).

**Alpha DMG (no Xcode):** push a tag like `alpha-0.2.0` on `main` to publish a [GitHub Release](https://github.com/mimikapp/mimik-mac/releases) (legacy `pre-beta-*` tags still work in CI). Download the latest alpha build:

https://github.com/mimikapp/mimik-mac/releases/latest/download/mimik.dmg

Optional: install [Ollama](https://ollama.com), then enable **Translation AI** in app Settings.

---

## Architecture

```
SwiftUI → Use cases → Repositories → Core Data
                    ↘ Git + exports on disk
                    ↘ Ollama (optional)
```

---

<p align="center">
  <a href="https://github.com/mimikapp/mimik-mac/issues">Issues</a> ·
  <a href="docs/CONTRIBUTING.md">Contributing</a> ·
  <a href="https://mimikapp.github.io">Website</a> ·
  <a href="https://github.com/mimikapp">@mimikapp</a>
</p>

<p align="center"><sub>Change once, reflect everywhere.</sub></p>