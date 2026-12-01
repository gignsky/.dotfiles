# SOPS_FILE := "../nix-secrets/secrets.yaml"

import "vm.just"

default:
	# @just --list | bat --file-name "justfile"
	@just --choose

#perform a lock update
lock:
  @nix-shell -p lolcat --run "echo 'Locking Nix Flake & Commiting Lock File' | lolcat 2> /dev/null"
  nix flake lock --commit-lock-file
  @nix-shell -p lolcat --run "echo 'For your convience, the two most recent git commit have been posted below:' | lolcat 2> /dev/null"
  git log -2

pre-pull-stash:
  @nix-shell -p lolcat --run "echo 'Running pre-pull stash on all files in dotfiles and nix-secrets' | lolcat 2> /dev/null"
  git stash push -m "pre-pull"
  cd ~/nix-secrets
  git stash push -m "pre-pull"
  cd ~/.dotfiles
	
post-pull-stash:
  @nix-shell -p lolcat --run "echo 'Running post-pull stash to unstash files stashed before the pre-pull' | lolcat 2> /dev/null"
  @- git stash pop "stash@{0}"
  cd ~/nix-secrets
  @- git stash pop "stash@{0}"
  cd ~/.dotfiles
  @nix-shell -p lolcat --run "echo 'Post-Pull Unstash Complete' | lolcat 2> /dev/null"

pull:
  @nix-shell -p lolcat --run "echo 'Running git pull on all files in dotfiles and nix-secrets' | lolcat 2> /dev/null"
  just pre-pull-stash
  git pull
  # Binary assets (wallpapers, etc.) are Git LFS-tracked; a plain `git pull`
  # leaves pointer files behind, which nix then copies into the store as-is.
  git lfs pull
  just pull-nix-secrets
  just post-pull-stash

pull-rebuild: sudo-keepalive
  just pull
  @nix-shell -p lolcat --run "echo 'Rebuilding...' | lolcat 2> /dev/null"
  just rebuild
  @nix-shell -p lolcat --run "echo 'Rebuilt.' | lolcat 2> /dev/null"

pull-home:
  @nix-shell -p lolcat --run "echo 'Rebuilding Home-Manager...' | lolcat 2> /dev/null"
  just pull
  just home 
  @nix-shell -p lolcat --run "echo 'Home-Manager Rebuilt.' | lolcat 2> /dev/null"

pull-rebuild-full: sudo-keepalive
  @nix-shell -p lolcat --run "echo 'Full Rebuild Running...' | lolcat 2> /dev/null"
  just pull-rebuild
  just pull-home
  @nix-shell -p lolcat --run "echo 'Full Rebuild Complete.' | lolcat 2> /dev/null"

pull-nix-secrets:
  cd ~/nix-secrets && git fetch && git pull && cd ~/.dotfiles

# Ask for the sudo password up front, then keep the credential fresh in the
# background until the calling `just` process exits. Add as a dependency to any
# recipe that eventually calls sudo, so the prompt shows up immediately instead
# of minutes later (after pre-commit/eval) when you've switched desktops.
[private]
sudo-keepalive:
	#!/usr/bin/env bash
	sudo -v || exit 1
	just_pid=$PPID
	(while kill -0 "$just_pid" 2>/dev/null; do sudo -n -v 2>/dev/null; sleep 60; done) </dev/null >/dev/null 2>&1 &

# Run before every rebuild, every time
rebuild-pre:
  @nix-shell -p lolcat --run 'echo "[PRE] Rebuilding NixOS..." | lolcat 2> /dev/null'
  just dont-fuck-my-build
  @nix-shell -p lolcat --run 'echo "Updating Nix-Secrets Repo..." | lolcat 2> /dev/null'

dont-fuck-my-build:
  @nix develop -c echo '*The Pre-Commit has been given a chance to Update!*'
  git ls-files --others --exclude-standard -- '*.nix' '*.sh' | xargs -r git add -v
  fupdate -y nix-secrets
  @nix-shell -p lolcat --run 'echo "Very little chance your build is fucked! 👍" | lolcat 2> /dev/null'

switch *args: sudo-keepalive
	just rebuild {{args}}
	just home {{args}}

clean:
  @echo "🧹 Starting smart clean process..."
  # Clean standard caches (safe)
  rm -rfv ~/.cargo/
  rm -rfv ~/.cache/pre-commit/
  rm -rfv ~/.cache/nvf/
  rm -rfv ~/.cache/starship/
  rm -rfv ~/.config/zsh/zplug
  rm -rfv ~/.config/roll-flow
  # Drop dotfiles result* links that spacedock already holds (pushes any it's missing)
  nu scripts/clean-results.nu
  # rm -rfv ~/.thunderbird/
  rm -rfv ~/.local/share/nvf/themery/state.json
  
  # Smart OpenCode cleanup - preserve history, clean configuration
  @echo "🔧 Smart OpenCode cleanup (preserving history)..."
  @if [ -d ~/.local/share/opencode ]; then \
    echo "📁 Backing up OpenCode history..."; \
    mkdir -p /tmp/opencode-backup; \
    cp -r ~/.local/share/opencode/log /tmp/opencode-backup/ 2>/dev/null || true; \
    cp -r ~/.local/share/opencode/storage /tmp/opencode-backup/ 2>/dev/null || true; \
    cp ~/.local/share/opencode/auth.json /tmp/opencode-backup/ 2>/dev/null || true; \
    echo "🗑️ Cleaning OpenCode config (will rebuild)..."; \
    rm -rf ~/.local/share/opencode/snapshot 2>/dev/null || true; \
    rm -rf ~/.local/share/opencode/exports 2>/dev/null || true; \
    rm -rf ~/.local/share/opencode/bin 2>/dev/null || true; \
    echo "📂 Restoring OpenCode history..."; \
    cp -r /tmp/opencode-backup/log ~/.local/share/opencode/ 2>/dev/null || true; \
    cp -r /tmp/opencode-backup/storage ~/.local/share/opencode/ 2>/dev/null || true; \
    cp /tmp/opencode-backup/auth.json ~/.local/share/opencode/ 2>/dev/null || true; \
    rm -rf /tmp/opencode-backup; \
    echo "✅ OpenCode history preserved, config cleaned"; \
  else \
    echo "ℹ️ OpenCode not yet initialized - nothing to clean"; \
  fi
  
  @if [ -d ~/.config/opencode ]; then \
    echo "🧹 Cleaning OpenCode config directory (preserving node_modules temporarily)..."; \
    mkdir -p /tmp/opencode-node-backup; \
    cp -r ~/.config/opencode/node_modules /tmp/opencode-node-backup/ 2>/dev/null || true; \
    rm -rf ~/.config/opencode; \
    mkdir -p ~/.config/opencode; \
    cp -r /tmp/opencode-node-backup/node_modules ~/.config/opencode/ 2>/dev/null || true; \
    rm -rf /tmp/opencode-node-backup; \
    echo "✅ OpenCode config cleaned (node_modules preserved for faster rebuild)"; \
  fi
  
  # Quick results cleanup
  nix run github:gignsky/gigpkgs#quick-results
  
  # Post-clean failsafe logging
  @echo "✅ Smart clean complete - OpenCode history preserved, configuration reset for rebuild"

# Run after every rebuild, some of the time
rebuild-post:
	# just check-sops
	@nix-shell -p lolcat --run 'echo "[POST] Rebuilt." | lolcat 2> /dev/null'
	@echo "✅ Rebuild completed successfully - engineering logs handled by rebuild script"
	-just cache-push /run/current-system

# Rebuild the system
rebuild *args: sudo-keepalive
	just rebuild-pre
	@nix-shell -p lolcat --run 'echo "[REBUILD] Attempting Rebuild..." | lolcat' 2> /dev/null
	nix run .#nixos-rebuild -- {{args}}
	just rebuild-post

# Rebuild-full with new shell
rebuild-full-new *args: sudo-keepalive
        just rebuild-full {{args}}
        nu

# Rebuild the system and check sops and home manager
rebuild-full *args: sudo-keepalive
	just rebuild {{args}}
	just home {{args}}

# Dry-activate rebuild: build and show what would be activated, without activating
rebuild-test *args: sudo-keepalive
	just rebuild -t {{args}}


# Test rebuild commands (dry-run evaluation without applying)
# Build (never activate) a host's system closure, then push it to the cache so
# the next host verifying the same roll substitutes instead of rebuilding.
# The named out-link keeps one cache root per verifier+target on the server.
test-rebuild host=`scripts/get-flake-target.sh`:
	@echo "Testing system build for {{host}} (no activation)..."
	nix build .#nixosConfigurations.{{host}}.config.system.build.toplevel --print-build-logs --out-link result-{{host}}-system
	-just cache-push result-{{host}}-system

# Same for the home-manager generation.
test-home host=`scripts/get-flake-target.sh`:
	@echo "Testing home-manager build for gig@{{host}} (no activation)..."
	nix build '.#homeConfigurations."gig@{{host}}".activationPackage' --print-build-logs --out-link result-{{host}}-home
	-just cache-push result-{{host}}-home

test-rebuild-full host=`scripts/get-flake-target.sh`:
	just test-rebuild {{host}}
	just test-home {{host}}

# Update the flake
update:
	just dont-fuck-my-build
	just rekey
	nix flake update --commit-lock-file

update-no-commit:
	just dont-fuck-my-build
	just rekey
	nix flake update

# Rebuild the system and update the flake
update-rebuild-no-commit: sudo-keepalive
	just update-no-commit
	just rebuild

# Rebuild the system and update the flake
update-rebuild: sudo-keepalive
	just update
	just rebuild

# Rebuild the system and update the flake with rebuild-post
update-rebuild-full: sudo-keepalive
	just update
	just rebuild
	just home

check:
	just dont-fuck-my-build
	nix flake check --keep-going --allow-import-from-derivation
	@nix-shell -p lolcat --run 'echo "[CHECK] Finished." | lolcat 2> /dev/null'

check-iso:
	just dont-fuck-my-build
	nix flake check --impure --no-build nixos-installer/.
	@nix-shell -p lolcat --run 'echo "[CHECK] Finished." | lolcat 2> /dev/null'

pre-commit:
	pre-commit run --all-files

show:
	just dont-fuck-my-build
	just om show .

om *ARGS:
	nix run github:juspay/omnix -- {{ ARGS }}

# switch:
#     sudo nixos-rebuild switch --flake ~/.dotfiles/.
#     home-manager switch --flake ~/.dotfiles/.
#

# Run before every home rebuild, on non-quick build
pre-home:
	just dont-fuck-my-build
	@nix-shell -p lolcat --run 'echo "[PRE-HOME] Finished." | lolcat 2> /dev/null'

# Runs after every home rebuild
post-home:
	@nix-shell -p lolcat --run 'echo "[POST-HOME] Finished." | lolcat 2> /dev/null'
	@echo "✅ Home-manager rebuild completed - engineering logs handled by rebuild script"
	-just cache-push ~/.local/state/home-manager/gcroots/current-home

home *ARGS:
  just pre-home
  @nix-shell -p lolcat --run 'echo "[HOME] Attempting Home Rebuild..." | lolcat 2> /dev/null'
  nix run .#home-switch -- {{ ARGS }}
  just post-home

# Runs just home
# home-core:

#nu'er home
nu home *ARGS:
  @just new home {{ARGS}}

# Runs just home and then zsh
new home *ARGS:
  just clean
  just home {{ARGS}}
  exec nu

home-trace:
	just dont-fuck-my-build
	home-manager switch --flake ~/.dotfiles/. --show-trace
	@nix-shell -p lolcat --run 'echo "[HOME-TRACE] Finished." | lolcat 2> /dev/null'

# Flags: --dry-run | --older-than 14d | --keep-results | --no-optimise | --no-trim
# On WSL also runs fstrim and stages the vhdx compaction script. See scripts/gc.nu.
# Drop cached result links, delete old system+user generations, GC, optimise
gc *args: sudo-keepalive
	nu scripts/gc.nu {{args}}

# Only remove dotfiles result* links that spacedock already holds (--dry-run, --force, --no-push)
clean-results *args:
	nu scripts/clean-results.nu {{args}}

pre-build:
	@nix-shell -p lolcat --run 'echo "Pre-Build Starting..." | lolcat 2> /dev/null'
	just dont-fuck-my-build
	rm -rfv result

build *args:
	just pre-build
	nix run .#flake-build -- {{args}}
	just post-build

post-build:
	@nix-shell -p lolcat --run 'echo "Build Finished." | lolcat 2> /dev/null'
	-just cache-push result
	nix run github:gignsky/gigpkgs#quick-results

# Fleet binary cache — read from vars/binary-cache.nix so moving the server
# to another host only requires editing that one file.
# See docs/guides/BINARY-CACHE.md.
cache_host := `nix eval --raw -f vars/binary-cache.nix sshTarget`
cache_url := `nix eval --raw -f vars/binary-cache.nix url`

# Push closures to the cache (default: current system + home generation). Skips if unreachable.
cache-push *paths:
	-nix run .#cache-push -- --to {{cache_host}} --server-host {{cache_host}} {{paths}}

# Have spacedock check watched repos (roll-flow) for new commits right now
cache-poke:
	ssh {{cache_host}} systemctl start --no-block binary-cache-watch.service

# Show cache health, timers and recent builder/watcher activity
cache-status:
	curl -fsS --max-time 3 {{cache_url}}/nix-cache-info
	ssh {{cache_host}} systemctl list-timers 'binary-cache-*' --no-pager
	ssh {{cache_host}} journalctl -u binary-cache-watch -u binary-cache-build -n 30 --no-pager

#
# test:
#     sudo nixos-rebuild test --flake ~/.dotfiles/.
#     home-manager switch --flake ~/.dotfiles/.

iso:
	# If we dont remove this folder, libvirtd VM doesn't run with the new iso...
	# rm ~/virtualization-boot-files/template/iso/nixos*
	just pre-build
	nix build ./nixos-installer#nixosConfigurations.iso.config.system.build.isoImage
	just post-build
	cp result/iso/nixos* ~/virtualization-boot-files/template/iso/.
	@nix-shell -p lolcat --run 'ls ~/virtualization-boot-files/template/iso | grep nixos | lolcat 2> /dev/null'
	rm -rfv result

iso-keep:
	just pre-build
	nix build ./nixos-installer#nixosConfigurations.iso.config.system.build.isoImage
	just post-build

keygen:
	echo "User Key @ ~/.config/sops/age/keys.txt"
	nix-shell -p age --run 'mkdir -p ~/.config/sops/age && age-keygen -o ~/.config/sops/age/keys.txt'
	echo "Host Key based on /etc/ssh/ssh_host_ed25519_key.pub"
	nix-shell -p ssh-to-age --run 'cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-to-age'
	echo "cat output from .config/sops/age/keys.txt"
	bat ~/.config/sops/age/keys.txt

# rebuild-pre: update-nix-secrets
#   git add *.nix
#
# rebuild-post:
#   just check-sops
#
# # Add --option eval-cache false if you end up caching a failure you can't get around
# rebuild: rebuild-pre
#   scripts/system-flake-rebuild.sh
#
# # Requires sops to be running and you must have reboot after initial rebuild
# rebuild-full: rebuild-pre && rebuild-post
#   scripts/system-flake-rebuild.sh
#
# # Requires sops to be running and you must have reboot after initial rebuild
# rebuild-trace: rebuild-pre && rebuild-post
#   scripts/system-flake-rebuild-trace.sh
#
diff:
	git diff ':!flake.lock'

#edit all sops files then rekey
sops:
  -just pull-nix-secrets
  @just sops-config-edit
  @just sops-edit
  @just sops-secrets
  @just rekey

#edit .sops.yaml only (no rekey)
sops-config-edit:
  -just pull-nix-secrets
  @nix-shell -p lolcat --run 'echo "Editing ~/nix-secrets/.sops.yaml" | lolcat 2> /dev/null'
  vi ~/nix-secrets/.sops.yaml

#edit secrets.yaml only (no rekey)
sops-edit:
  -just pull-nix-secrets
  @nix-shell -p lolcat --run 'echo "Editing ~/nix-secrets/secrets.yaml" | lolcat 2> /dev/null'
  sops ~/nix-secrets/secrets.yaml

#alias for the sops-secrets command
notes-edit: 
  # -git add notes.md
  # -git commit -m "updated notes via just notes"
  @just sops-secrets
  # @just rekey

# Edit secret notes and commit
notes-edit-commit: notes-edit 
  just rekey

# commit regular note file (deprecated - notes moved to annex)
# noted:
#   git add notes.md
#   git commit -m "new notes!!"
#   @nix-shell -p lolcat --run 'echo "It is so Noted!!" | lolcat 2> /dev/null'

#edit secret notes.mdl only (no rekey)
sops-secrets:
  -just pull-nix-secrets
  @nix-shell -p lolcat --run 'echo "Editing ~/nix-secrets/notes.md" | lolcat 2> /dev/null'
  sops ~/nix-secrets/notes.md

notes-commit:
  @just sops-secrets
  @nix-shell -p lolcat --run 'echo "Committing notes.md" | lolcat 2> /dev/null'
  cd ../nix-secrets && (\
  git add -u && (git commit --no-verify -m "chore: updating notes" || true) && git push \
  )
  @nix-shell -p lolcat --run 'echo "Updated Notes!" | lolcat 2> /dev/null'

# Update the keys in the secrets file without pre-commit hooks (for bootstrap)
rekey:
  @just dont-fuck-my-build
  -just pull-nix-secrets
  @nix-shell -p lolcat --run 'echo "Rekeying with sops: ~/nix-secrets/secrets.yaml" | lolcat 2> /dev/null'
  cd ~/nix-secrets && (\
  nix-shell -p sops --run "sops updatekeys -y secrets.yaml" && \
  nix-shell -p sops --run "sops updatekeys -y notes.md" && \
  git add -u && (git commit --no-verify -m "chore: rekey" || true) && git push \
  )
  @nix-shell -p lolcat --run 'echo "Updated Secrets!" | lolcat 2> /dev/null'
  @just dont-fuck-my-build
  nix flake update nix-secrets --commit-lock-file

sops-fix:
  just pre-home
  just update-nix-secrets
  systemctl --user reset-failed
  home-manager switch --refresh --flake ~/.dotfiles/.
  just home

update-nix-secrets:
	just rekey
	(cd ../nix-secrets && git fetch && git rebase) || true
	nix flake update nix-secrets --commit-lock-file

store-photo:
	nix-shell -p graphviz nix-du --run "nix-du -s=500MB | \dot -Tpng > store.png"

bootstrap *args:
	just dont-fuck-my-build
	nix run .#bootstrap-nixos -- {{args}}

#   echo $SOPS_FILE
#   PS_AGE_KEY_FILE=~/.config/sops/age/keys.txt

# age-key:
#   -keygen
#
# rekey:
#   cd ../nix-secrets && (\
#     sops updatekeys -y secrets.yaml && \
#     (pre-commit run --all-files || true) && \
#     git add -u && (git commit -m "chore: rekey" || true) && git push \
#   )
# check-sops:
#   scripts/check-sops.sh
#
# update-nix-secrets:
#   (cd ../nix-secrets && git fetch && git rebase) || true
#   nix flake update nix-secrets
#
# iso:
#   # If we dont remove this folder, libvirtd VM doesn't run with the new iso...
#   rm -rf result
#   nix build ./nixos-installer#nixosConfigurations.minimalIso.config.system.build.isoImage
#
# # iso-install DRIVE: iso
# #   sudo dd if=$(eza --sort changed result/iso/*.iso | tail -n1) of={{DRIVE}} bs=4M status=progress oflag=sync
#
# disko DRIVE PASSWORD:
#   echo "{{PASSWORD}}" > /tmp/disko-password
#   sudo nix --experimental-features "nix-command flakes" run github:nix-community/disko -- \
#     --mode disko \
#     disks/btrfs-luks-impermanence-disko.nix \
#     --arg disk '"{{DRIVE}}"' \
#     --arg password '"{{PASSWORD}}"'
#   rm /tmp/disko-password
#
# sync USER HOST:
#   rsync -av --filter=':- .gitignore' -e "ssh -l {{USER}}" . {{USER}}@{{HOST}}:nix-config/
#
# sync-secrets USER HOST:
#   rsync -av --filter=':- .gitignore' -e "ssh -l {{USER}}" . {{USER}}@{{HOST}}:nix-secrets/

# Interactive script packager with fzf selection and OpenCode test generation
package-script:
	nix run .#package-script

# Check hardware configuration synchronization
check-hardware:
	nix run .#check-hardware-config

# Pull the latest tdarr-node image and restart whichever nodes are running on this host
update-tdarr: sudo-keepalive
  @nix-shell -p lolcat --run 'echo "Pulling latest tdarr-node image..." | lolcat 2> /dev/null'
  sudo podman pull ghcr.io/haveagitgat/tdarr_node:latest
  @nix-shell -p lolcat --run 'echo "Restarting running Tdarr nodes..." | lolcat 2> /dev/null'
  sudo systemctl try-restart tdarr.target
  @nix-shell -p lolcat --run 'echo "tdarr-node updated. ✅" | lolcat 2> /dev/null'

# Start every Tdarr node on this host (gig.tdarrNode, containers/services/tdarr-node.nix)
tdarr-on: sudo-keepalive
  sudo systemctl start tdarr.target
  @just tdarr-status

# Stop every Tdarr node on this host
tdarr-off: sudo-keepalive
  sudo rm -f /run/tdarr-yield/hold
  sudo systemctl stop tdarr.target
  @just tdarr-status

# Freeze every Tdarr node now (jobs keep their place) until tdarr-resume
tdarr-pause: sudo-keepalive
  sudo touch /run/tdarr-yield/hold
  @echo "Hold set — nodes pause within a few seconds. Game-yielding nodes stay paused while a game runs."

# Lift the tdarr-pause hold (nodes resume after the watcher's resumeAfter delay)
tdarr-resume: sudo-keepalive
  sudo rm -f /run/tdarr-yield/hold
  @echo "Hold lifted — nodes resume once nothing else is holding them (default 60s)."

# Show Tdarr node units, container state, and recent pause/resume decisions
tdarr-status:
  @systemctl list-units --all --no-pager 'tdarr.target' 'podman-tdarr-node*' 'tdarr-yield-*'
  @echo
  @sudo podman ps -a --filter name=tdarr-node --format 'table {{{{.Names}}\t{{{{.Status}}\t{{{{.Image}}'
  @echo
  @test -e /run/tdarr-yield/hold && echo "Hold: SET (just tdarr-resume to lift)" || echo "Hold: none"
  @journalctl -q --no-pager -n 10 -u 'tdarr-yield-*' --output=short || true
