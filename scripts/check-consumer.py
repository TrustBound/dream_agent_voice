"""Check public imports and the exact downstream dependency graph."""
from pathlib import Path
import subprocess
import tomllib

root = Path(__file__).resolve().parents[1]
consumer = root / "scripts/consumer"
name = tomllib.loads((root / "gleam.toml").read_text())["name"]


def packages(folder):
    data = tomllib.loads((folder / "manifest.toml").read_text())
    return {p["name"]: p for p in data["packages"]}


subprocess.run(["gleam", "build", "--warnings-as-errors"], cwd=consumer, check=True)
graph = packages(consumer)
target = graph.pop(name)
if target["source"] != "local" or (consumer / target["path"]).resolve() != root:
    raise SystemExit("The consumer must build the current checkout")
direct = tomllib.loads((root / "gleam.toml").read_text())["dependencies"]
if set(target["requirements"]) != set(direct):
    raise SystemExit("Consumer lock differs from the local package requirements")
locked = packages(root)
for key, source in graph.items():
    if source != locked.get(key):
        raise SystemExit(f"Consumer resolution differs for {key}")
# The voice boundary compiles without a server, media library or audio device.
core = {"dream_agent", "dream_access", "dream_json", "dream_errors", "dream_uuid",
        "gleam_erlang", "gleam_json", "gleam_otp", "gleam_stdlib", "gleam_time"}
if set(graph) != core:
    raise SystemExit(f"Review the core dependency changes: {sorted(set(graph) ^ core)}")
print("Verified public consumer", name, sorted(graph))
subprocess.run(["gleam", "test"], cwd=consumer, check=True)
