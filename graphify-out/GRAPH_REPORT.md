# Graph Report - ComfyColab  (2026-12-06)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 314 nodes · 743 edges · 11 communities (7 shown, 4 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 10 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `b8757170`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Community 0
- Community 1
- Community 2
- Community 3
- Community 4
- Community 5
- Community 6
- Community 7
- Community 8
- Community 9

## God Nodes (most connected - your core abstractions)
1. `start_tailscale_ssh_tunnel()` - 20 edges
2. `launch_setup()` - 19 edges
3. `run_comfyui()` - 18 edges
4. `create_compact_nodes_backup()` - 18 edges
5. `ensure_pixaroma_latest()` - 17 edges
6. `main()` - 15 edges
7. `get_pytorch_cuda_index_url()` - 14 edges
8. `download_model_file()` - 13 edges
9. `install_custom_nodes_requirements()` - 13 edges
10. `setup_all_custom_nodes()` - 11 edges

## Surprising Connections (you probably didn't know these)
- `main()` --calls--> `main()`  [EXTRACTED]
  comfycolab/cli.py → scripts/local_connect.py
- `load_or_save_tokens()` --calls--> `get_colab_secret()`  [EXTRACTED]
  comfycolab/downloader.py → comfycolab/environment.py
- `on_button_click()` --calls--> `process_batch_text()`  [EXTRACTED]
  comfycolab/__init__.py → comfycolab/downloader.py
- `launch_setup()` --calls--> `mount_google_drive()`  [EXTRACTED]
  comfycolab/__init__.py → comfycolab/environment.py
- `ensure_pixaroma_latest()` --calls--> `cleanup_duplicate_encoded_files()`  [EXTRACTED]
  comfycolab/custom_nodes.py → comfycolab/storage.py

## Import Cycles
- None detected.

## Communities (11 total, 4 thin omitted)

### Community 0 - "Community 0"
Cohesion: 0.07
Nodes (21): load_model_subfolders(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), _resolve_remote_filename(), scan_model_folders(), mount_google_drive() (+13 more)

### Community 1 - "Community 1"
Cohesion: 0.07
Nodes (21): main(), run_doctor(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability() (+13 more)

### Community 2 - "Community 2"
Cohesion: 0.06
Nodes (21): _compute_requirements_stamp(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path() (+13 more)

### Community 3 - "Community 3"
Cohesion: 0.07
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 4 - "Community 4"
Cohesion: 0.09
Nodes (14): stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui() (+6 more)

### Community 5 - "Community 5"
Cohesion: 0.12
Nodes (11): create_compact_nodes_backup(), _iter_backup_files(), launch_and_run(), launch_setup(), start_comfyui_and_tunnel(), start_custom_nodes_backup_daemon(), _sync_worker(), start_output_to_input_sync_daemon() (+3 more)

### Community 6 - "Community 6"
Cohesion: 0.11
Nodes (18): jobs, verify, python-version, name, on, pull_request, push, branches (+10 more)

## Knowledge Gaps
- **1 isolated node(s):** `comfycolab`
  These have ≤1 connection - possible missing edges. (Counts symbols only; 134 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **4 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ensure_pixaroma_latest()` connect `Community 2` to `Community 0`, `Community 1`, `Community 3`, `Community 4`?**
  _High betweenness centrality (0.030) - this node is a cross-community bridge._
- **What connects `comfycolab` to the rest of the system?**
  _1 weakly-connected nodes found - possible missing edges._
- **Should `Community 0` be split into smaller, more focused modules?**
  _Cohesion score 0.06779661016949153 - nodes in this community are weakly interconnected._
- **Why does `run_comfyui()` connect `Community 4` to `Community 0`, `Community 1`, `Community 2`, `Community 3`, `Community 5`?**
  _High betweenness centrality (0.028) - this node is a cross-community bridge._
- **Should `Community 1` be split into smaller, more focused modules?**
  _Cohesion score 0.06836055656382335 - nodes in this community are weakly interconnected._
- **Why does `create_compact_nodes_backup()` connect `Community 5` to `Community 0`, `Community 1`, `Community 2`, `Community 3`?**
  _High betweenness centrality (0.027) - this node is a cross-community bridge._
- **Should `Community 2` be split into smaller, more focused modules?**
  _Cohesion score 0.06033182503770739 - nodes in this community are weakly interconnected._