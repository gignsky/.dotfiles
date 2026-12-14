# Ready Room — the ship's Computer: an MCP door onto the annex, served from
# spacedock. The module comes from the `ready-room` flake input
# (gignsky/ready-room, nix/module.nix); the config beside this file holds no
# secret. See ready-room's docs/spacedock.md for the whole walk.
{
  config,
  inputs,
  lib,
  options,
  pkgs,
  ...
}:
let
  # The repositories the crew may work on, and the Computer indexes. One list.
  allowedRepos = {
    ready-room = {
      url = "git@github.com:gignsky/ready-room.git";
      # Roll branches only (ready-room's CLAUDE.md), but a crewman whose
      # charter grants `graduate` may push `rolling` by `rf graduate` (Lord
      # Gig, 3 December 2026; the hook of 10 December 2026): the pre-push
      # hook lets that one push through, as a fast-forward, for a crewman
      # holding the power and refuses it to every other. `main` and `master`
      # stay refused to every crewman (promotion stays Lord Gig's). The
      # dotfiles below keep `rolling` and `develop` protected: no crew
      # graduation there without his permission.
      # Needs ready-room's roll/44-1210-crew-graduation-grant (the
      # `graduateBranches` option) in the `ready-room` input; an input without
      # it refuses this option at evaluation, so bump the input first.
      branchesOnly = true;
      protectedBranches = [
        "main"
        "master"
        "rolling"
      ];
      graduateBranches = [ "rolling" ];
      # The Computer and the crew read it at its rolling branch (Lord Gig,
      # 1 December 2026: the rolling branch, so what is in flight is in the
      # record); `rf create` still cuts a roll off master.
      ref = "rolling";
    };
    dotfiles = {
      url = "git@github.com:gignsky/.dotfiles.git";
      branchesOnly = true;
      # Read at the rolling branch, `develop` (.roll-flow.toml), for the same
      # reason: a patch is drawn against what is in flight.
      ref = "develop";
      # The crew's pre-push hook defaults to main, master and rolling; this
      # repo's rolling branch is `develop` (.roll-flow.toml), so name it too.
      # Setting the list replaces the default, hence the old three kept.
      protectedBranches = [
        "main"
        "master"
        "rolling"
        "develop"
      ];
    };
    # Private. The Computer's clone needs ready-room/living-world-key (read
    # only) and the crew's ready-room/crew-living-world-key (read-write),
    # both in nix-secrets before the switch (Lord Gig, 4 December 2026).
    living-world = {
      url = "git@github.com:gignsky/living-world.git";
      branchesOnly = true;
      # Full control of living-world is the crew's (Lord Gig, 4 December
      # 2026): its trunk and `rolling` are open to the crew's pushes. The
      # empty list replaces the default (main, master, rolling).
      protectedBranches = [ ];
    };
  };

  # Crew-only repositories: the crew may work on them, the Computer does not
  # index them (cashconsults-website, kottonmouth, christina-website). Their
  # clones are reached through the GitHub App alone (no sshKeyFile), and the
  # Computer's copies need a read deploy key ready-room/<name>-key that these
  # repos do not have, so they stay out of indexedRepos. To index one later:
  # (a) Lord Gig makes a read-only deploy key on the repo and puts it in
  # nix-secrets as ready-room/<name>-key, then the name moves into
  # allowedRepos; or (b) a ready-room roll lets the Computer's copies be
  # pulled with the App too. Not here, by design: column-and-coin as a crew
  # working repository waits on a code law both captains must mark.
  crewOnlyRepos = {
    cashconsults-website = {
      url = "git@github.com:gignsky/cashconsults-website.git";
      branchesOnly = true;
    };
    # In kottonmouth and christina-website a push to `rolling` deploys a beta
    # site from a workflow (rolling-preview.yml), so the crew's pre-push hook
    # must refuse it. Trunks, as this repo's flake.nix follows them: `main`
    # for kottonmouth, `master` for christina-website. Both are named in both
    # lists, with the default three (setting the list replaces the default).
    # Their own `.roll-flow.toml` was not visible from here: if either repo
    # has another long-lived branch, add it here.
    kottonmouth = {
      url = "git@github.com:gignsky/kottonmouth.git";
      branchesOnly = true;
      protectedBranches = [
        "main"
        "master"
        "rolling"
      ];
    };
    christina-website = {
      url = "git@github.com:gignsky/christina-website.git";
      branchesOnly = true;
      protectedBranches = [
        "main"
        "master"
        "rolling"
      ];
    };
  };

  # The Computer reads her own clone of each allowed repository, under
  # /var/lib/ready-room/clones/<name>, apart from the crew's working clones,
  # pulled with a read-only deploy key of its own: GitHub attaches a deploy
  # key to one repository only, so the annex's read key cannot serve them.
  # Flip once, for every name in allowedRepos, the private half of a
  # read-only deploy key on that repo sits in nix-secrets as
  #   ready-room:
  #     <name>-key:   e.g. ready-room-key, dotfiles-key
  # (`clones.<name>.sshKeyFile` is in the pinned input, ready-room v0.6.2.)
  # Flipped 1 December 2026 (Lord Gig: the first officer reaches the ready
  # room, and patches are drawn against the dotfiles through the door); the
  # two keys must sit in nix-secrets before the switch.
  haveRepoKeys = true;
  indexedRepos = lib.optionalAttrs haveRepoKeys allowedRepos;
  repoKey = name: config.sops.secrets."ready-room/${name}-key".path;

  # How the Computer reads each allowed repository, by name. A name missing
  # here is indexed whole, with no law.
  indexRules = {
    ready-room.law = "CLAUDE.md";
    dotfiles = {
      law = "CLAUDE.md";
      # The sops files: never opened, listed or named, not even as
      # ciphertext, dropped by path before anything is read (as the annex's
      # library/sealed/ is). Today the secrets and their creation rules live
      # in gignsky/nix-secrets, and no sops file is tracked here; these are
      # the paths sops files have held in this repo's history (removed
      # 23 September 2024), sealed in case one returns. A sops file at any
      # new path must be added here.
      sealed = [
        ".sops.yaml"
        "secrets.yaml"
        "hosts/common/core/resources/secrets.yaml"
      ];
    };
  };

  # One [[repos]] block per indexed repository, appended to ready-room.toml,
  # so the index is written from the same list the crew are. TOML's strings
  # and arrays of strings share JSON's syntax, hence toJSON.
  repoBlock =
    name: _:
    let
      rules = indexRules.${name} or { };
    in
    ''

      [[repos]]
      name = ${builtins.toJSON name}
      path = ${builtins.toJSON "/var/lib/ready-room/clones/${name}"}
      pull = true
    ''
    + lib.optionalString (rules ? sealed) "sealed = ${builtins.toJSON rules.sealed}\n"
    + lib.optionalString (rules ? law) "law = ${builtins.toJSON rules.law}\n";

  # Calls: Scribby's live notes (ready-room `calls` and `call`, read-only).
  # On once both halves are here: Scribby's container on this host, and a
  # ready-room input that knows the [calls] table. An older core refuses an
  # unknown table at start, so the block waits on the input, not on a flag.
  scribbyHere = config.virtualisation.oci-containers.containers ? scribbydascribe;
  callsReady = scribbyHere && builtins.pathExists "${inputs.ready-room}/crates/rr-core/src/calls.rs";
  callsBlock = lib.optionalString callsReady ''

    [calls]
    # Scribby's recordings, read as they grow; never written. Every server's
    # calls (Lord Gig, 21 Nov 2026: live notes for everything). To narrow it,
    # name servers by id or name: guilds = ["Column & Coin"]
    sessions_dir = "/var/lib/scribbydascribe/sessions"
  '';

  # Column & Coin, held whole by this one core (ready-room roll/13-1130-shared-
  # crew; Lord Gig, 30 Nov 2026): the core sees all of it and beams onto its
  # pad with repo = "column-and-coin". Lord Gig's user space (ready-room.toml,
  # [[users]]) reaches it with the annex. Since 0.9.3 (roll/47-1211-user-spaces)
  # there is one core, one binary and no guest line or second service.
  #
  # USER SPACES (Lord Gig, 11 December 2026): Lilu is a user of this one
  # core, not a second service. Her [[users]] block is written below with
  # her passphrase path; Lord Gig is the owner (ready-room.toml). Her space
  # reaches column-and-coin alone: 0.9.3 refuses a house that is the annex or
  # holds a sealed room. She has no mail token and no call servers today, as
  # her old instance had none (haveLiluMailToken was false, callGuildIds was
  # empty); to give her either, add mail_token_file / call_guilds to her block.
  # To disable her again, remove her [[users]] block, her secret and her
  # ingress below, in one commit.
  #
  # Gated on the input carrying the guest line, as the calls block is.
  sharedCrewReady = builtins.pathExists "${inputs.ready-room}/crates/rr-core/src/guestline.rs";
  sharedCrewBlock = lib.optionalString sharedCrewReady ''

    [beam]
    # Two pads are in reach (the annex's and Column & Coin's): a beam naming no
    # repository lands on the annex's.
    home = "annex"

    [[users]]
    # Lilu, a user of this core (docs/user-spaces.md): her own passphrase, never
    # Lord Gig's, and the one house she reaches. Never the annex. Her crew line
    # (hire, wake, crew) is carried in process and held to this house; cc-
    # librarian and the pad are as before. Notices of her hires land on the
    # annex pad (beam.home).
    name = "Lilu"
    passphrase_file = ${builtins.toJSON config.sops.secrets."ready-room-lilu/door-passphrase".path}
    repo = "column-and-coin"

    [[repos]]
    # All of Column & Coin (Lord Gig, 30 Nov 2026: so the Ready Room sees all
    # that is built there), not one folder alone. Its pad and its crew
    # room are under ready-room/; this core pushes there with its own
    # read-write deploy key (sops ready-room/column-and-coin-write-key).
    name = "column-and-coin"
    path = "/var/lib/ready-room/clones/column-and-coin"
    pull = true
    law = "ready-room/LAW.md"
    pad = "ready-room/transporter pad/"
    filed = "ready-room/filed/"
    crew = "ready-room/crew/"
    # The viewscreen (0.9.4): outside the pad and the filed room.
    viewscreen = "ready-room/viewscreen/"
  '';

  extraToml =
    callsBlock + sharedCrewBlock + lib.concatStrings (lib.mapAttrsToList repoBlock indexedRepos);
  configFile =
    if extraToml == "" then
      ./ready-room.toml
    else
      pkgs.writeText "ready-room.toml" (builtins.readFile ./ready-room.toml + extraToml);

  # Flip once the secrets sit in nix-secrets (`just sops`), owned by the
  # service user:
  #   ready-room:
  #     door-token:      <any long random string>
  #     annex-key:       <private half of a read-only deploy key on gignsky/annex>
  #     annex-key-rw:    <private half of a read-write deploy key on gignsky/annex>
  #     door-passphrase: <the phrase Lord Gig types on the door's sign-in page>
  # Until then the service is declared but not enabled, so the host still
  # evaluates and builds.
  haveSecrets = true;

  # The crew, confined (work order "a real runner on spacedock", 19 Nov 2026).
  # Flip once these sit in nix-secrets (`just sops`). Each stays root-owned:
  # systemd hands it to the crew's units as a credential, and the crew user
  # can read no sops file and holds no key to decrypt one.
  #   ready-room:
  #     crew-claude-token:   <the token `claude setup-token` prints>
  #     crew-ready-room-key: <private half of a read-write deploy key on gignsky/ready-room>
  #     crew-dotfiles-key:   <private half of a read-write deploy key on gignsky/.dotfiles>
  haveCrewSecrets = true;
  # `services.ready-room.crew` is in the pinned input (ready-room v0.6.2);
  # the option check stays so an older pin still evaluates.
  crewOn = haveSecrets && haveCrewSecrets && options.services.ready-room ? crew;

  # Fastmail: the Computer's own read-only JMAP token, so it can read mail
  # (16 Nov 2026 ruling: one token per agent, read-only to start; made as in
  # the Fastmail runbook, section 7: Type JMAP, Scopes "Read-only access"
  # only). Flip once it sits in nix-secrets (`just sops`) as
  #   ready-room:
  #     fastmail-token: <the token Fastmail shows once, on creation>
  # Owned by the service user, like the door token. The core is handed the
  # file's path, never the token, as $RR_FASTMAIL_TOKEN_FILE, beside the JMAP
  # session resource it starts from (Fastmail's developer page: send the token
  # as `Authorization: Bearer <token>`). The core reads it from ready-room
  # roll/11-1123-mail on (the `mail` and `mail_item` tools), where the module
  # takes the file as `mailTokenFile` and refuses a guest handed the same
  # file. An older pin gets the variable through `environment` instead and
  # ignores it, so the flag only puts the secret in place until the input
  # carries the mail roll. This token is the Captain's alone; Lilu's Computer
  # has none for now (user spaces, below).
  haveFastmailToken = true;
  fastmailOn = haveSecrets && haveFastmailToken;
  mailOption = options.services.ready-room ? mailTokenFile;
  fastmailToken = config.sops.secrets."ready-room/fastmail-token".path;

  # The App's block list (ready-room roll/26-1203-token-block-list, work order
  # of 3 December 2026). It replaces the allow-list: the helper mints a token
  # for any repo of the owner bar the names below. Applied only once the pinned
  # input has the option, as the blocks above wait on their input: an older
  # module has no `blockedRepos` and refuses an unknown option. That older
  # module also derives RR_GH_REPOS from `crew.repos` itself, and the new one
  # derives RR_GH_BLOCKED and sets no RR_GH_REPOS (its helper refuses to run if
  # that is set), so nothing here sets either variable: the one guard below
  # is the whole switch, and this file never writes RR_GH_REPOS.
  blockListReady =
    options.services.ready-room ? crew
    && options.services.ready-room.crew ? githubApp
    && options.services.ready-room.crew.githubApp ? blockedRepos;
  # The annex is off the list (Lord Gig, 11 December 2026, by voice): the crew
  # clone it, sparse and without library/sealed, to place files at his order
  # (ready-room roll/46-1211-annex-crew-clone; its hook allows main, fast-forward
  # only, nothing sealed or sops). Offered to him and not yet marked:
  # nix-secrets, open-vpn-certs, spacedock-secrets, Obsidian-Vault,
  # realmofreason. When he rules, edit this one list (an empty list is
  # valid: setting it replaces the module's default of annex alone).
  blockedRepos = [ ];

  # A user of their own with clones apart from ~gig/local_repos, the claude
  # CLI on their path, the token from sops. Reports reach the pad through the
  # core's beam, so the crew need no reach into the annex. On the dotfiles:
  # branches only (a pre-push hook; protect `main` and `develop` on GitHub as
  # well), never a rebuild or deploy (no privilege), no sops key. See
  # ready-room's nix/crew.nix.
  crew = {
    config = lib.optionalAttrs crewOn {
      sops.secrets = {
        "ready-room/github-app-key" = { };
        "ready-room/crew-claude-token" = { };
        "ready-room/crew-ready-room-key" = { };
        "ready-room/crew-dotfiles-key" = { };
        "ready-room/crew-living-world-key" = { };
      };
      # The LFS filter config (filter.lfs.clean/smudge/process/required) for
      # every git user on this host, the crew and the service alike, written to
      # /etc/gitconfig. The crew's own git config is environment config and
      # leaves the system file in force.
      programs.git = {
        enable = true;
        lfs.enable = true;
      };
      services.ready-room.crew = {
        enable = true;
        tokenFile = config.sops.secrets."ready-room/crew-claude-token".path;
        claudePackage = pkgs.unstable.claude-code;
        # `nix develop` for the repos' own gates; builds only, never a switch.
        # `rf` (roll-flow) for `rf verify` and `rf graduate`: the same package
        # Lord Gig's user gets (home/gig/common/core/roll-flow.nix).
        # `git-lfs` so the LFS clean/smudge filter (programs.git.lfs, above) can
        # run in crew clones: the annex sends *.pdf through LFS, and PDFs the
        # crew committed without it went in as raw files.
        extraPath = [
          config.nix.package
          pkgs.roll-flow
          pkgs.git-lfs
        ];
        # The keyed repos keep their deploy key as the App's fallback; the
        # crew-only ones are served by the App alone.
        repos =
          lib.mapAttrs (
            name: r: r // { sshKeyFile = config.sops.secrets."ready-room/crew-${name}-key".path; }
          ) allowedRepos
          // crewOnlyRepos;
        githubApp = {
          appId = 6048085;
          installationId = 188774411;
          privateKeyFile = config.sops.secrets."ready-room/github-app-key".path;
        }
        // lib.optionalAttrs blockListReady { inherit blockedRepos; };
      };
      # The crew find <nixpkgs> at the fleet's own pin (`nix-shell -p`,
      # `nix-build '<nixpkgs>'`) instead of spending turns hunting for a
      # channel the confined user has none of (the GitHub App wake of
      # 3 December 2026 died at its turn cap doing so). ready-room's crew
      # module has no environment option, so this sets the wake unit itself;
      # NixOS merges it with the module's HOME, RR_CREW_WORKDIR and git settings.
      systemd.services."ready-room-crew@".environment.NIX_PATH = "nixpkgs=${inputs.nixpkgs}";
    };
  };

  # The core's own GitHub App (ready-room roll/37-1208-crew-clone-at-wake): a
  # repository a charter brings in (cashdesk, cashconsults-website) is cloned
  # by the core over https, and git asks the App helper for the password.
  # Same App and same key file as the crew's: systemd reads it (LoadCredential)
  # into the core's unit, so no sops file changes. Applied only once the
  # pinned input has the option; an older module refuses an unknown one.
  coreAppReady = options.services.ready-room ? githubApp;
  coreApp = {
    config = lib.optionalAttrs (crewOn && coreAppReady) {
      services.ready-room.githubApp = {
        appId = 6048085;
        installationId = 188774411;
        privateKeyFile = config.sops.secrets."ready-room/github-app-key".path;
        inherit blockedRepos;
      };
    };
  };
in
{
  imports = [
    inputs.ready-room.nixosModules.default
    crew
    coreApp
  ];

  config = lib.mkIf haveSecrets {
    sops.secrets = {
      "ready-room/door-token".owner = "ready-room";
      # Two deploy keys on gignsky/annex: annex-key (read-only) does every
      # clone, fetch and pull; annex-key-rw (read-write) is used only by
      # `git push` — each beam to the transporter pad and each pad review.
      "ready-room/annex-key".owner = "ready-room";
      "ready-room/annex-key-rw".owner = "ready-room";
      "ready-room/door-passphrase".owner = "ready-room";
      # Lilu's passphrase: the key her old instance already declared in sops
      # (ready-room-lilu: door-passphrase), now read by the one core.
      "ready-room-lilu/door-passphrase".owner = "ready-room";
      "ready-room/column-and-coin-key".owner = "ready-room";
      "ready-room/column-and-coin-write-key".owner = "ready-room";
    }
    # One read-only deploy key per allowed repository, for the Computer's clone.
    // lib.mapAttrs' (
      name: _: lib.nameValuePair "ready-room/${name}-key" { owner = "ready-room"; }
    ) indexedRepos
    // lib.optionalAttrs fastmailOn {
      "ready-room/fastmail-token".owner = "ready-room";
    };

    # Scribby's folder is root's (0750); its group lets the core read the
    # recordings' live notes. Read only: the unit's ProtectSystem = "strict"
    # leaves it no write there, and the core never tries.
    users.users.ready-room.extraGroups = lib.mkIf callsReady [ "scribbydascribe" ];

    # The door listens on the LAN (ready-room.toml binds 0.0.0.0:7474). Do not
    # forward it on the router: away from the house it is reached through the
    # cloudflared tunnel below, which terminates TLS at Cloudflare.
    networking.firewall.allowedTCPPorts = [ 7474 ];

    # Where the station's signed releases are placed for the door to serve
    # (door.station_dir in ready-room.toml). Written by gig with
    # `scripts/station-release.sh fetch`; read by the ready-room service
    # (ProtectSystem=strict leaves it readable). Public files, no secret.
    systemd.tmpfiles.rules = [ "d /var/lib/ready-room-station 0755 gig users - -" ];

    services = {

      ready-room = {
        enable = true;
        # ready-room.toml, with a [[repos]] block per indexed repository.
        inherit configFile;
        doorTokenFile = config.sops.secrets."ready-room/door-token".path;
        sshKeyFile = config.sops.secrets."ready-room/annex-key".path; # reads
        sshWriteKeyFile = config.sops.secrets."ready-room/annex-key-rw".path; # pushes
        # Opens the OAuth door (ready-room roll/1-1116-oauth): claude.ai adds
        # https://ready-room.giglab.dev/mcp as a custom connector and signs in
        # on the passphrase page the core serves. The bearer token still works.
        passphraseFile = config.sops.secrets."ready-room/door-passphrase".path;
        # Cloned into /var/lib/ready-room/clones/annex before the first start,
        # then pulled every five minutes by the core's watcher.
        # The allowed repositories follow, each with its own read key.
        clones = {
          annex.url = "git@github.com:gignsky/annex.git";
        }
        # Column & Coin, whole, with its own read and write keys (sharedCrewBlock).
        // lib.optionalAttrs sharedCrewReady {
          column-and-coin = {
            url = "git@github.com:gignsky/column-and-coin.git";
            sshKeyFile = config.sops.secrets."ready-room/column-and-coin-key".path;
            sshWriteKeyFile = config.sops.secrets."ready-room/column-and-coin-write-key".path;
          };
        }
        // lib.mapAttrs (name: r: {
          inherit (r) url;
          # The branch the Computer reads, when the list names one.
          ref = r.ref or null;
          sshKeyFile = repoKey name;
        }) indexedRepos;
        # git-lfs: /etc/gitconfig marks the LFS filter required (programs.git.lfs,
        # above), so the core's pulls of the annex, which tracks *.pdf in LFS,
        # need the binary on the service PATH or a checkout would fail.
        # For `summaries = "haiku"` add the claude CLI too (pkgs.claude-code).
        extraPath = [ pkgs.git-lfs ];
      }
      # Mail, read-only (haveFastmailToken above). The session URL is the
      # core's default, Fastmail's own.
      // lib.optionalAttrs (fastmailOn && mailOption) {
        mailTokenFile = fastmailToken;
      }
      // lib.optionalAttrs (fastmailOn && !mailOption) {
        environment.RR_FASTMAIL_TOKEN_FILE = fastmailToken;
      };

      # Public road: https://ready-room.giglab.dev/mcp, for merlin and the phone
      # (Pebble) away from home. Same tunnel as kottonmouth-keeper.nix and
      # christina-auth.nix (NixOS merges tunnels.<id>.ingress across files);
      # giglab.dev is in the same Cloudflare account as kottonmouthband.com.
      # The whole hostname is routed: /mcp (the door), /oauth/* and
      # /.well-known/* (the OAuth sign-in claude.ai needs), /health. The locks
      # are the door's own — bearer token or OAuth access token — since the
      # phone client cannot do a Cloudflare Access login; see ready-room.toml.
      #
      # Its proxied CNAME  ready-room -> <tunnel-id>.cfargotunnel.com  is
      # upserted on every switch by giglab-dns (hosts/spacedock/
      # cloudflare-dns.nix); the apex/DDNS records are left untouched.
      cloudflared.tunnels."1a878786-561d-427c-90cd-358f1b82aea4".ingress."ready-room.giglab.dev" = {
        service = "http://127.0.0.1:7474";
      };

      # Lilu's hostname, carried over from her old instance (11 December 2026):
      # the same tunnel, now pointed at the one door (door.public_urls in
      # ready-room.toml), so her connector's address is unchanged. Her CNAME
      # is the one already in Cloudflare.
      cloudflared.tunnels."1a878786-561d-427c-90cd-358f1b82aea4".ingress."lilu.giglab.dev" = {
        service = "http://127.0.0.1:7474";
      };
    };
  };
}
