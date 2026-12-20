# Agents

## Deploying

- Install and deploy only through the Justfile (`just switch`, `just update`,
  `just build`, …), never with a raw `nixos-rebuild`, also not with
  `--target-host`.
- lab builds from its own checkout of this repo, so a change has to be pushed
  and reach that checkout first; then `ssh lab just -f home-server/Justfile switch`.
