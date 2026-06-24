# Codebase Memory MCP — Godot Plugin

## Prerequisites

- **Godot 4.x** (engine)
- **[codebase-memory-mcp](https://github.com/DeusData/codebase-memory-mcp)** binary installed on your system

## 1. Install the codebase-memory-mcp binary

### macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/main/install.sh | bash
```

With graph visualization UI:

```bash
curl -fsSL https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/main/install.sh | bash -s -- --ui
```

### Windows (PowerShell)

```powershell
irm https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/main/scripts/setup-windows.ps1 | iex
```

### Verify installation

```bash
codebase-memory-mcp cli list_projects
```

If the binary is on your PATH, the plugin will auto-detect it on startup.

## 2. Install the Godot plugin

Copy the `addons/codebase_memory_mcp/` directory into your Godot project:

```
your_project/
├── addons/
│   └── codebase_memory_mcp/     ← copy this folder
│       ├── plugin.cfg
│       ├── plugin.gd
│       ├── codebase_memory_mcp_dock.gd
│       └── codebase_memory_mcp_dock.tscn
├── project.godot
└── ...
```

Then enable it in the Godot editor:

1. Open your project in Godot
2. Go to **Project → Project Settings → Plugins**
3. Find **Codebase Memory MCP** in the list
4. Toggle the **Enable** checkbox to on

A dock labeled "Codebase Memory MCP" will appear on the right side of the editor.

## 3. First use

1. The dock auto-detects the `codebase-memory-mcp` binary — the status label shows "Found: /path/to/binary"
2. Click **Index Project** (or press **Ctrl+Shift+I**) to build the knowledge graph for your project
3. Once indexed, use the **Querying** menu or hotkeys to explore:
   - **Ctrl+Shift+A** — Architecture Overview
   - **Ctrl+Shift+C** — Call Graph (trace a function)
   - **Ctrl+Shift+Q** — Cypher Query Creator
   - **Ctrl+Shift+S** — Semantic Search
   - **Ctrl+Shift+V** — Launch the 3D graph visualizer in your browser

## 4. Troublehsooting

| Symptom | Fix |
|---------|-----|
| "codebase-memory-mcp not found" | Install the binary (step 1) and restart Godot |
| "repo_path is required" | Make sure your project is saved to disk before indexing |
| Plugin doesn't appear in Plugins list | Verify the folder structure matches step 2 exactly |
| Visualizer won't start | Download the `--ui` variant of the binary |
