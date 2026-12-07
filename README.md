# Evolution

[![CI](https://github.com/arrase/Evolution/actions/workflows/ci.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/ci.yml)
[![CodeQL](https://github.com/arrase/Evolution/actions/workflows/codeql.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/codeql.yml)
[![Security Audit](https://github.com/arrase/Evolution/actions/workflows/security.yml/badge.svg)](https://github.com/arrase/Evolution/actions/workflows/security.yml)
[![Docs](https://img.shields.io/badge/Docs-GitHub%20Pages-38BDF8?logo=materialformkdocs&logoColor=white)](https://arrase.github.io/Evolution/)

**Don't command civilizations—shape their world and watch local AI decide their fate.**

**Evolution** is a 3D bio-cultural and geopolitical sandbox built with **Godot** and powered by local LLMs via **[Ollama](https://ollama.com/)**. You act as **Selective Pressure**: sculpt terrain, shift climates and sea levels, pit rival evolutionary philosophies against each other, and watch autonomous societies grow from frontier camps into walled metropolises—trading, forging alliances, extracting tribute, fighting sieges, enduring epidemics, and diverging into new species with zero scripted bots.

![Evolution — The Crossroads Basin 3D Tabletop Diorama](gh-pages/assets/img/screenshot_four_realms_3d.png)

---

## Why Evolution?

- **Real Local AI, Zero Scripted Bots** — Every settlement thinks for itself through a local Ollama model (`gemma4:e4b-it-qat` by default, or any chat model installed in Ollama). Open the **Mind** inspector at any moment to read *why* a society made its decision, what diplomatic envoy it sent, and what it plans next.
- **Play as Selective Pressure** — Raise mountains, flood coastal land bridges, enrich fertile valleys, or trigger scarcity across a sculpted 3D tabletop world, then watch how each culture adapts under real resource and metabolic constraints.
- **Emergent History & Evolution** — Alliances deepen into multi-hex walled unions, aggressive powers force neighbors into tributary vassalage (until vassals revolt), overcrowded cities risk contagious epidemics, cultural rifts spark schisms, and isolated colonies evolve into new lineages.
- **4 Playable Worlds & Custom Forge** — Launch 1v1 evolutionary duels or 4-faction geopolitics across *The Rift and the Savanna*, *The Crossroads Basin*, *Darwin's Archipelago*, and *The Finite Island*—or design your own strategies, doctrines, and traits in the built-in **Strategy & Trait Forge**.
- **Bilingual Interface (EN / ES)** — Built-in English and Spanish support with analytical map lenses, a live Chronicle feed, Diplomacy Ledger, and interactive Phylo-Cultural Lineage Tree.

---

## Inside the Simulation

| Living 3D Settlements & Farmlands | Inside the AI's Mind |
| :---: | :---: |
| ![3D Settlements, Walls & Rural Hinterlands](gh-pages/assets/img/screenshot_settlement_tiers_hinterlands.png) | ![AI Mind Inspector — Reasoning, Plans & Ethos](gh-pages/assets/img/screenshot_inspector_mind.png) |

| Emergent Diplomacy & Vassalage | Phylo-Cultural Lineage Tree |
| :---: | :---: |
| ![Diplomacy & Interactions Ledger](gh-pages/assets/img/screenshot_diplomacy_modal.png) | ![Phylo-Cultural Lineage Tree](gh-pages/assets/img/screenshot_tree_modal.png) |

---

## Quick Start

### 1. Start Ollama
Evolution runs entirely on local AI via **[Ollama](https://ollama.com/)** (no cloud API keys required).
1. Install and start [Ollama](https://ollama.com/).
2. Pull the default model (or let Evolution pull it with one click on first launch):
   ```bash
   ollama pull gemma4:e4b-it-qat
   ```

### 2. Download & Launch
Grab the latest prebuilt binary from [**GitHub Releases**](https://github.com/arrase/Evolution/releases/latest):

<details>
<summary><strong>Linux (x86_64)</strong></summary>

```bash
tar -xzf evolution-linux-x86_64.tar.gz
chmod +x evolution-linux-x86_64
./evolution-linux-x86_64
```
</details>

<details>
<summary><strong>Windows (x86_64)</strong></summary>

Extract `evolution-windows-x86_64.zip` and run `evolution-windows-x86_64.exe` *(if SmartScreen prompts, choose **More info → Run anyway**)*.
</details>

<details>
<summary><strong>macOS (Apple Silicon & Intel)</strong></summary>

Extract `evolution-macos-universal.zip` to get `Evolution.app`, then clear the unsigned-app quarantine flag on first run:
```bash
xattr -dr com.apple.quarantine Evolution.app
open Evolution.app
```
</details>

<details>
<summary><strong>Run from Source (Godot 4.7+)</strong></summary>

```bash
godot --path .
```
</details>

---

## Deep-Dive Documentation

All simulation formulas, scenarios, controls, cognitive modes, architecture, and developer guides live on the [**Evolution Documentation Site**](https://arrase.github.io/Evolution/):

| Guide | What You'll Find |
| :--- | :--- |
| [**Overview**](https://arrase.github.io/Evolution/) | Full simulation pillars and visual tour |
| [**Worlds, Biomes & Presets**](https://arrase.github.io/Evolution/worlds_biomes/) | Detailed breakdown of all 4 scenarios, biomes, and tidal cycles |
| [**6-Axis Thermodynamics & Catalog**](https://arrase.github.io/Evolution/thermodynamics_catalog/) | Evolutionary strategies, traits, cultural traditions, and conservation laws |
| [**Generational Loop & Dynamics**](https://arrase.github.io/Evolution/turn_iterations_mechanics/) | Settlement tiers, hinterlands, diplomacy, sieges, vassalage, epidemics, and speciation |
| [**Cognitive Engine & Ollama AI**](https://arrase.github.io/Evolution/cognitive_engine/) | Structured JSON `/api/chat` prompting, KV-cache optimization, and Ollama integration |
| [**HUD, Modals & God-Mode Tools**](https://arrase.github.io/Evolution/ui_tools_controls/) | Camera controls, shortcuts, map lenses, terraforming brushes, and analytical modals |
| [**Architecture & Developer Guide**](https://arrase.github.io/Evolution/architecture_developer/) | Layered codebase structure, 3D diorama pipeline, headless test suite, and screenshot capture |
