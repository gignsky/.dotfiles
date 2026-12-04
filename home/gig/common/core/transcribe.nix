# transcribe.nix — one command, audio in, a speaker-labelled transcript out.
# WhisperX: faster-whisper for the words, wav2vec2 forced alignment for the
# timing, pyannote for who-spoke-when.
#
# Import from home.nix:      imports = [ ./transcribe.nix ];
#
# TWO MODES
#
#   Separate sessions — each file transcribed on its own, each into its own
#   session directory:
#       transcribe s1.mp3 s2.mp3 s3.mp3
#     ->  s1/s1.transcript.md   s2/s2.transcript.md   s3/s3.transcript.md
#
#   One session in clips — -c welds them into one continuous recording FIRST,
#   then transcribes once:
#       transcribe -c "7.28.26 - "*.mp3
#     ->  7.28.26/7.28.26.transcript.md   (+ a Clips table of offsets)
#
#   Why -c matters: speaker labels cannot be shared across separate runs.
#   Transcribe three clips singly and SPEAKER_00 in clip one has no relation
#   to SPEAKER_00 in clip two. Welded first, one clustering covers the whole
#   session and the labels mean something end to end.
#
# EACH SESSION DIRECTORY HOLDS
#   <name>.transcript.md   ← the readable one: Clips, Voices, then the talk
#   <name>.speakers        ← name-mapping sheet: SPEAKER_00=  (fill in the names)
#   <name>.srt  <name>.json
#   <name>.raw.json/.raw.srt   appear after the first -a: the untouched
#                          SPEAKER_00-style originals, kept so the sheet can
#                          be edited and applied again
#
# FLAGS
#   -n N        exact number of distinct VOICES, if truly known
#   -n MIN-MAX  a range, e.g. -n 5-14 — the right choice for TTRPG
#   -c          combine all inputs into one session before transcribing
#   -o NAME     name the session (default: common prefix of the filenames)
#   -k          keep the combined audio file (default: deleted after)
#   -v          stream each segment's text as it is transcribed
#   -a PATH     APPLY NAMES: take the filled-in .speakers sheet of an existing
#               session (PATH = the session directory, or its .speakers /
#               .json / .transcript.md) and rewrite the transcript, srt and
#               json with names instead of SPEAKER_00 — no audio, no models,
#               takes a second. Edit the sheet and run it again any time;
#               two labels given the same name merge into one voice.
#   -d DEVICE   auto (default) | cuda | cpu — see GPU AND CPU below
#   -m MODEL    override the model, e.g. -m small or -m medium for a faster,
#               rougher pass on CPU (never switched silently)
#   -b N        override the batch size
#   -f          fast: beam size 1 (greedy decoding). Roughly halves the
#               decoding time on CPU for a small accuracy cost.
#   -N          no diarization: words only, no speakers, no token needed
#
# ── GPU AND CPU: CHOSEN AT RUN TIME ──────────────────────────────────────
# Two engines are built, and the script picks between them when it runs:
#   * the stock nixpkgs whisperx — CPU only, always present, cached upstream;
#   * a CUDA whisperx (CUDA ctranslate2 + the prebuilt CUDA torch wheel),
#     built only on hosts that set  transcribe.gpu.enable = true;  (ganoslal).
# On a host with the CUDA engine the script asks nvidia-smi for the best card
# that can use it (compute capability >= 7.0, >= 4 GB, most memory wins — so
# the RTX 3060 Ti is chosen and the GTX 970 never is), proves CUDA actually
# initialises, and runs float16 with a batch sized to the card's memory.
# Anything short of that — no NVIDIA card, no driver, CUDA refusing to start —
# prints one plain line saying why and runs on CPU: int8, every core, batch 8.
# Scoped to this tool: nixpkgs.config.cudaSupport is NOT set and nothing but
# ctranslate2 (built for one GPU architecture) and the torch family is rebuilt
# or fetched differently, and only inside this package's closure.
#
# ── SPEAKERS: WHAT CAN GO WRONG, AND HOW IT NOW SHOWS ────────────────────
# Diarization needs a Hugging Face token AND your acceptance of the gated
# pyannote model's terms (the page of the model named in `diarizeModel`
# below). Before any audio work, a preflight proves both, and stops with a
# specific message if either fails. After the run, a transcript with no
# speaker labels at all is an error, not a quiet success (use -N to ask for
# one on purpose). The engine's full output is kept in <name>.engine.log
# when a run fails.
#
# ── ON SPEAKER COUNTS, AND WHY TTRPG IS DIFFERENT ────────────────────────
# Pyannote clusters on VOICE EMBEDDINGS — the acoustic print of a voice, not
# the identity of a person. A player doing a character voice yields a
# different embedding and lands in a different cluster. So for a table of
# five humans voicing a dozen characters, the true acoustic count is nearer
# twelve, and pinning -n 5 forces distinct voices into wrong clusters.
#
# Over-segmentation is recoverable; under-segmentation is not. Merging two
# labels is a find-and-replace. Splitting one merged label back into two
# people cannot be done without re-running the hour. So: give a generous
# RANGE (humans as floor, characters as ceiling) or none at all, and let it
# over-split. The Voices legend and the .speakers sheet make the merging
# afterwards quick.

{
  pkgs,
  lib,
  config,
  ...
}:

let
  cfg = config.transcribe;

  # ── Knobs ────────────────────────────────────────────────────────────
  # large-v3-turbo: roughly 4x faster than large-v3 for a modest accuracy
  # loss, mostly on rare proper nouns. For multi-hour sessions with
  # crosstalk and character voices, decisively the better trade — large-v3
  # ran ~2.8x realtime, which is a whole working day for a three-hour game.
  # (-m overrides it for one run.)
  model = "large-v3-turbo";
  language = "en"; # "" to auto-detect, at the cost of a probe pass

  # The gated pyannote model. The preflight and whisperx are both given this
  # name, so they cannot disagree about which page's terms must be accepted.
  diarizeModel = "pyannote/speaker-diarization-community-1";

  # Device, compute type and batch size are NOT knobs any more: the script
  # chooses them when it runs (see GPU AND CPU in the header).
  langArgs = lib.optionalString (language != "") ''--language "${language}"'';

  # ── The two engines ──────────────────────────────────────────────────
  # CPU: the stock package, straight from the cache.
  cpuEnv = pkgs.python3.withPackages (ps: [ ps.whisperx ]);

  # GPU: an instance of nixpkgs of our own, so that allowing unfree (CUDA)
  # for this one tool does not touch the system's config. cudaSupport is NOT
  # turned on globally — that would rebuild torch, onnx, opencv and the rest
  # from source. Instead, inside a python set private to this package:
  #   * torch / torchaudio / torchvision become the prebuilt upstream CUDA
  #     wheels (torch-bin & co: a download, not a compile);
  #   * ctranslate2's C++ library is built with CUDA + cuDNN for ONE GPU
  #     architecture (cfg.gpu.cudaArch), which is the only real compile.
  # Everything else that depends on torch (pyannote, transformers, ...) is
  # rebuilt as plain Python packaging — minutes, no compilers.
  gpuPkgs = import pkgs.path {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
  ct2Cuda =
    (gpuPkgs.ctranslate2.override {
      withCUDA = true;
      withCuDNN = true;
    }).overrideAttrs
      (old: {
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          (lib.cmakeFeature "CUDA_ARCH_LIST" cfg.gpu.cudaArch)
        ];
      });
  gpuPython = gpuPkgs.python3.override {
    packageOverrides = self: super: {
      # torch-bin carries none of the passthru attributes that torch's
      # dependants read (torchcodec wants rocmSupport, etc).
      torch = self.torch-bin.overrideAttrs (old: {
        passthru = (old.passthru or { }) // {
          cudaSupport = true;
          rocmSupport = false;
          inherit (gpuPkgs) cudaPackages;
        };
      });
      torchaudio = self.torchaudio-bin;
      torchvision = self.torchvision-bin;
      # torch-bin depends on triton-bin; whisperx asks for triton directly,
      # and two tritons in one closure fail the duplicate check.
      triton = self.triton-bin;
      # torchcodec (pyannote's audio decoder): the prebuilt PyPI wheel, like
      # torch-bin. Built from source against torch-bin, its CMake step chases
      # one missing CUDA piece after another (torch-bin's config demands a
      # monolithic toolkit), and its CUDA path is only GPU video decoding.
      # The wheel ships one set of libs per FFmpeg major (4..8); only the set
      # matching nixpkgs' ffmpeg is kept and patched, the loader skips the
      # rest.
      torchcodec = self.buildPythonPackage {
        pname = "torchcodec";
        version = "0.11.1";
        format = "wheel";
        src = gpuPkgs.fetchurl {
          url = "https://files.pythonhosted.org/packages/5d/b2/85ad7a81f387e40983c21bc94da0c333974afb41f38c3a85d25875274187/torchcodec-0.11.1-cp313-cp313-manylinux_2_28_x86_64.whl";
          sha256 = "5eee69971cec1147a03b8a6b678b5dfbeff0b2c71ed7929e488391f9fbcd630c";
        };
        nativeBuildInputs = [ gpuPkgs.autoPatchelfHook ];
        buildInputs = [
          gpuPkgs.ffmpeg.lib
          gpuPkgs.stdenv.cc.cc.lib
          self.python
        ];
        dependencies = [ self.torch ];
        preInstall = ''
          addAutoPatchelfSearchPath "${self.torch}/${self.python.sitePackages}/torch"
        '';
        postInstall = ''
          d="$out/${self.python.sitePackages}/torchcodec"
          for v in 4 5 6 7 8; do
            [ "$v" = "${lib.versions.major gpuPkgs.ffmpeg.version}" ] && continue
            rm -f "$d"/libtorchcodec_*"$v".so
          done
        '';
        dontStrip = true;
        pythonImportsCheck = [ "torchcodec" ];
      };
      ctranslate2 = super.ctranslate2.override { ctranslate2-cpp = ct2Cuda; };
    };
  };
  gpuEnv = gpuPython.withPackages (ps: [
    (ps.whisperx.override {
      cudaSupport = true;
      ctranslate2-cpp = ct2Cuda;
    })
  ]);

  # ── The progress filter ──────────────────────────────────────────────
  # WhisperX emits bare "Progress: 11.11%..." lines (resetting per phase),
  # "Transcript: [a --> b] text" lines, and a good deal of logger noise.
  # This collapses all of it to one live status line, and shows the
  # transcript stream only when asked.
  progress = pkgs.writeText "transcribe-progress.py" ''
    import re, select, sys, time

    try:
        total_audio = float(sys.argv[1])
    except (IndexError, ValueError):
        total_audio = 0.0
    verbose = len(sys.argv) > 2 and sys.argv[2] == "1"
    tty = sys.stderr.isatty()

    PHASES = [("voice activity detection", "listening for speech"),
              ("Performing transcription", "transcribing"),
              ("Performing alignment", "aligning timestamps"),
              ("Performing diarization", "separating voices"),
              ("Assigning speaker", "separating voices")]
    NOISE = ("Lightning automatically upgraded", "upgrade_checkpoint",
             "TensorFloat", "degrees of freedom", "sequences.std",
             "torchaudio", "Using model:", "Loading diarization model")

    run_start = time.monotonic()
    phase, phase_start = "loading models", run_start


    def hms(s):
        s = int(max(s, 0))
        h, m, sec = s // 3600, (s % 3600) // 60, s % 60
        return f"{h}h{m:02d}m" if h else (f"{m}m{sec:02d}s" if m else f"{sec}s")


    def status(extra=""):
        line = f"   {hms(time.monotonic() - run_start):>7}  {phase}"
        if extra:
            line += f"  {extra}"
        sys.stderr.write("\r\033[2K" + line[:110] if tty else line + "\n")
        sys.stderr.flush()


    def nl():
        if tty:
            sys.stderr.write("\n")
            sys.stderr.flush()


    if total_audio:
        print(f"   {hms(total_audio)} of audio", file=sys.stderr, flush=True)
    status()

    while True:
        if not select.select([sys.stdin], [], [], 20)[0]:
            status("still working")
            continue
        line = sys.stdin.readline()
        if not line:
            break
        line = line.rstrip("\n")
        if not line.strip() or any(n in line for n in NOISE):
            continue

        m = re.search(r"Progress:\s*([0-9.]+)\s*%", line)
        if m:
            pct = float(m.group(1))
            el = time.monotonic() - phase_start
            eta = el * (100 - pct) / pct if pct > 0.5 else 0
            status(f"{pct:5.1f}%" + (f"  ~{hms(eta)} left" if eta else ""))
            continue

        t = re.match(r"Transcript:\s*\[([0-9.]+)\s*-->\s*([0-9.]+)\]\s*(.*)", line)
        if t:
            if verbose:
                nl()
                print(f"   {hms(float(t.group(1)))}  {t.group(3).strip()}",
                      file=sys.stderr, flush=True)
                status()
            continue

        hit = next((lab for key, lab in PHASES if key in line), None)
        if hit:
            if hit != phase:
                nl()
                phase, phase_start = hit, time.monotonic()
                status()
            continue

        # Swallow logger chatter and stack-trace continuation lines;
        # anything else is a real message and deserves to be seen.
        if " - INFO - " in line or " - WARNING - " in line or line.startswith("  "):
            continue

        nl()
        print(line, file=sys.stderr, flush=True)
        status()

    nl()
    print(f"   engine done in {hms(time.monotonic() - run_start)}",
          file=sys.stderr, flush=True)
  '';

  # ── The weld check ───────────────────────────────────────────────────
  # Malformed mp3 frames make ffmpeg complain loudly ("Header missing",
  # "Error submitting packet to decoder") while discarding only the bad
  # packet and resyncing — almost always harmless. Rather than silence
  # those warnings, we check the arithmetic and say plainly whether audio
  # was actually lost, BEFORE committing hours of compute to it.
  driftCheck = pkgs.writeText "transcribe-weld-check.py" ''
    import sys

    expected = float(sys.argv[1] or 0)
    actual = float(sys.argv[2] or 0)
    drift = actual - expected

    if abs(drift) > 2.0:
        direction = "short of" if drift < 0 else "past"
        sys.stderr.write(
            f"   !! the weld runs {abs(drift):.1f}s {direction} the sum of "
            f"the clips ({actual:.0f}s against {expected:.0f}s expected).\n"
            "      Decode errors above may have dropped real audio — look "
            "before trusting this transcript.\n")
    else:
        sys.stderr.write(f"   welded {int(actual // 60)}m of audio, intact "
                         f"(drift {drift:+.2f}s)\n")
  '';

  # ── The formatter ────────────────────────────────────────────────────
  # WhisperX's own .txt writer silently DROPS the speaker labels, which is
  # the whole point of the exercise. So we render the JSON ourselves:
  # consecutive segments from one voice merged into single turns, a Clips
  # table when several were welded together, and a Voices legend ranking
  # each voice by speaking time with a sample utterance — which is how you
  # work out who is who when there are eleven of them.
  formatter = pkgs.writeText "whisperx-to-markdown.py" ''
    import json, sys, pathlib

    src = pathlib.Path(sys.argv[1])
    dst = pathlib.Path(sys.argv[2])
    title = sys.argv[3]
    legend_path = pathlib.Path(sys.argv[4])
    clips_path = (pathlib.Path(sys.argv[5])
                  if len(sys.argv) > 5 and sys.argv[5] else None)
    # Optional 6th argument: a filled-in .speakers sheet to apply. When given
    # the sheet is read, never rewritten.
    names_path = (pathlib.Path(sys.argv[6])
                  if len(sys.argv) > 6 and sys.argv[6] else None)

    names = {}
    if names_path and names_path.exists():
        for ln in names_path.read_text().splitlines():
            if "=" not in ln or ln.lstrip().startswith("#"):
                continue
            label, _, name = ln.partition("=")
            if label.strip() and name.strip():
                names[label.strip()] = name.strip()

    segments = json.loads(src.read_text()).get("segments", [])

    turns = []
    for seg in segments:
        who = seg.get("speaker") or "UNKNOWN"
        who = names.get(who, who)
        text = (seg.get("text") or "").strip()
        if not text:
            continue
        if turns and turns[-1]["speaker"] == who:
            turns[-1]["text"] += " " + text
            turns[-1]["end"] = seg.get("end", turns[-1]["end"])
        else:
            turns.append({"speaker": who, "start": seg.get("start", 0.0),
                          "end": seg.get("end", 0.0), "text": text})


    def stamp(sec):
        sec = int(sec)
        h, m, s = sec // 3600, (sec % 3600) // 60, sec % 60
        return f"{h:d}:{m:02d}:{s:02d}" if h else f"{m:d}:{s:02d}"


    def dur(sec):
        sec = int(sec)
        h, m, s = sec // 3600, (sec % 3600) // 60, sec % 60
        return f"{h}h{m:02d}m" if h else (f"{m}m{s:02d}s" if m else f"{s}s")


    stats = {}
    for t in turns:
        st = stats.setdefault(t["speaker"],
                              {"secs": 0.0, "turns": 0, "long": ""})
        st["secs"] += max(t["end"] - t["start"], 0)
        st["turns"] += 1
        if len(t["text"]) > len(st["long"]):
            st["long"] = t["text"]

    total_secs = sum(s["secs"] for s in stats.values()) or 1
    order = sorted(stats.items(), key=lambda kv: -kv[1]["secs"])

    out = [f"# {title}", ""]
    out.append(f"*{len(turns)} turns · {len(stats)} voices · "
               f"{dur(total_secs)} of speech*")

    if clips_path and clips_path.exists():
        rows = [ln.split("\t", 1) for ln in
                clips_path.read_text().splitlines() if "\t" in ln]
        if len(rows) > 1:
            out += ["", "## Clips", "", "| # | Begins at | Clip |",
                    "| --- | --- | --- |"]
            for i, (off, name) in enumerate(rows, 1):
                out.append(f"| {i} | `{stamp(float(off))}` | {name} |")
            out += ["", "*Offsets are approximate to within a second or so —"
                    " container padding accumulates across joins.*"]

    out += ["", "## Voices", "",
            "| Voice | Speaking | Share | Turns | Longest utterance begins |",
            "| --- | --- | --- | --- | --- |"]
    for who, st in order:
        sample = st["long"][:70].replace("|", "\\|")
        if len(st["long"]) > 70:
            sample += "…"
        out.append(f"| `{who}` | {dur(st['secs'])} | "
                   f"{100 * st['secs'] / total_secs:.0f}% | {st['turns']} "
                   f"| {sample} |")
    out += ["",
            "> Voices are acoustic, not people — a player in a character voice",
            "> appears as a separate voice. Name or merge them in the",
            "> .speakers sheet, then run: transcribe -a <this directory>",
            "", "---", ""]

    for t in turns:
        out.append(f"**{t['speaker']}** &nbsp;`{stamp(t['start'])}`")
        out += ["", t["text"], ""]

    dst.write_text("\n".join(out))
    if names_path is None:
        sheet = ["# Fill in a name after each =, then apply it with:",
                 "#     transcribe -a <this session's directory>",
                 "# Leave a name blank to keep the SPEAKER_nn label. Give two",
                 "# labels the same name to merge them into one voice.",
                 "# Safe to edit and apply again as often as you like.", ""]
        for who, st in order:
            sample = st["long"][:80].replace("\n", " ")
            sheet.append(f"# {dur(st['secs'])} · {st['turns']} turns · "
                         f"\"{sample}\"")
            sheet.append(f"{who}=")
            sheet.append("")
        legend_path.write_text("\n".join(sheet))
    print(f"   {dst.name} — {len(turns)} turns, {len(stats)} voices, "
          f"{dur(total_secs)} of speech")
  '';

  # ── The diarization preflight ────────────────────────────────────────
  # Runs BEFORE any audio work. The token and the gated-model terms are the
  # two things that most often sink diarization, and whisperx only finds out
  # after transcribing and aligning the whole recording. Here both are proven
  # in seconds, with a message that says which one is wrong.
  preflight = pkgs.writeText "transcribe-preflight.py" ''
    import os, sys

    model = sys.argv[1]
    token = os.environ.get("HF_TOKEN", "")
    url = f"https://huggingface.co/{model}"


    def die(why, fix):
        sys.stderr.write(f"\n!! Speaker separation cannot run: {why}\n"
                         f"   {fix}\n"
                         "   (Nothing was transcribed. -N skips speakers on "
                         "purpose.)\n")
        sys.exit(2)


    try:
        from huggingface_hub import hf_hub_download, whoami
        from huggingface_hub.errors import (GatedRepoError, HfHubHTTPError,
                                            RepositoryNotFoundError)
    except Exception as e:  # noqa: BLE001
        die(f"huggingface_hub would not import ({e})", "Broken install.")

    try:
        who = whoami(token=token)["name"]
    except HfHubHTTPError as e:
        code = getattr(e.response, "status_code", None)
        if code in (401, 403):
            die("Hugging Face rejected the token (401).",
                "It is wrong, revoked or expired. Make a new Read token at "
                "huggingface.co/settings/tokens and put it in "
                "~/.config/whisperx/token (a sops secret on this setup).")
        who = None
    except Exception:  # noqa: BLE001 - offline: the cache may still serve
        who = None

    acct = f" (user {who})" if who else ""
    try:
        hf_hub_download(model, "config.yaml", token=token)
    except (GatedRepoError, RepositoryNotFoundError):
        die(f"the token is valid{acct} but has no "
            f"access to {model}.",
            f"Log in as that user and accept the terms at {url} "
            "(the 'Agree and access repository' button), then run again.")
    except HfHubHTTPError as e:
        code = getattr(e.response, "status_code", None)
        if code in (401, 403):
            die(f"access to {model} refused ({code}).",
                f"Accept the terms at {url} with the account the token "
                "belongs to.")
        die(f"Hugging Face answered {code} for {model}.", "Try again later.")
    except Exception as e:  # noqa: BLE001
        die(f"could not reach Hugging Face for {model} and it is not "
            f"cached ({type(e).__name__}).",
            "Check the network once; after one good run it works offline.")

    sys.stderr.write(f"   speaker model ok ({model}"
                     f"{acct})\n")
  '';

  # ── The label check ──────────────────────────────────────────────────
  # After the engine: diarization must actually have labelled the words.
  labelCheck = pkgs.writeText "transcribe-label-check.py" ''
    import json, sys

    segs = json.load(open(sys.argv[1])).get("segments", [])
    want = int(sys.argv[2] or 0)
    labels = {s["speaker"] for s in segs if s.get("speaker")}
    unlabelled = sum(1 for s in segs if not s.get("speaker"))

    if segs and not labels:
        sys.stderr.write(
            "\n!! The engine finished but NO segment carries a speaker "
            "label.\n   Diarization did not run or found no voices. Not "
            "writing an unlabelled transcript as if it were good.\n")
        sys.exit(3)
    if unlabelled:
        sys.stderr.write(f"   note: {unlabelled} of {len(segs)} segments "
                         "have no speaker (shown as UNKNOWN)\n")
    if len(labels) == 1 and want != 1:
        sys.stderr.write(
            "   !! only ONE voice was found. For several people try "
            "-n 2-6 (a range) on the next run.\n")
    sys.stderr.write(f"   {len(labels)} voices labelled\n")
  '';

  # ── The name applier ─────────────────────────────────────────────────
  # Rewrites json and srt from the untouched originals through the sheet.
  applyNames = pkgs.writeText "transcribe-apply-names.py" ''
    import json, pathlib, re, sys

    raw_json, raw_srt, sheet, out_json, out_srt = map(pathlib.Path,
                                                      sys.argv[1:6])
    names = {}
    for ln in sheet.read_text().splitlines():
        if "=" not in ln or ln.lstrip().startswith("#"):
            continue
        label, _, name = ln.partition("=")
        if label.strip() and name.strip():
            names[label.strip()] = name.strip()

    data = json.loads(raw_json.read_text())
    seen = {s.get("speaker") for s in data.get("segments", [])}
    for seg in data.get("segments", []):
        if seg.get("speaker") in names:
            seg["speaker"] = names[seg["speaker"]]
        for w in seg.get("words", []):
            if w.get("speaker") in names:
                w["speaker"] = names[w["speaker"]]
    out_json.write_text(json.dumps(data, ensure_ascii=False, indent=2))

    if raw_srt.exists():
        text = raw_srt.read_text()
        pat = re.compile(r"\[(" + "|".join(map(re.escape, names)) + r")\]") \
            if names else None
        out_srt.write_text(pat.sub(lambda m: f"[{names[m.group(1)]}]", text)
                           if pat else text)

    unknown = sorted(k for k in names if k not in seen)
    if unknown:
        sys.stderr.write("   !! in the sheet but not in this session: "
                         + ", ".join(unknown) + "\n")
    open_ = sorted(k for k in seen if k and k not in names)
    print(f"   {len([k for k in names if k in seen])} names applied"
          + (f"; still unnamed: {', '.join(open_)}" if open_ else ""))
  '';

  transcribe = pkgs.writeShellApplication {
    name = "transcribe";
    runtimeInputs = [
      pkgs.ffmpeg
      pkgs.python3
      pkgs.coreutils
    ];
    text = ''
      usage() {
        cat >&2 <<'USAGE'
      usage: transcribe [-c] [-n N|MIN-MAX] [-o NAME] [-k] [-v] [-d DEV] [-m MODEL]
                        [-b N] [-f] [-N] <audio>...
             transcribe -a <session-dir | .speakers | .json | .transcript.md>

        -n N        exact number of distinct VOICES, if truly known
        -n MIN-MAX  a range, e.g. -n 5-14 — right when people put on
                    character voices; over-splitting is recoverable,
                    merging labels afterwards is a find-and-replace
        -c          COMBINE all inputs into one session first, then
                    transcribe once. Use for clips of a single sitting:
                    speaker labels cannot be shared across separate runs.
        -o NAME     name the session (default: common filename prefix)
        -k          keep the combined audio (default: deleted after)
        -v          stream each segment's text as it is transcribed
        -a PATH     APPLY the filled-in .speakers sheet of a finished session:
                    names replace SPEAKER_00 in the transcript, srt and json.
                    No audio, no models. Re-run after editing the sheet.
        -d DEVICE   auto (default) | cuda | cpu
        -m MODEL    use another model for this run (e.g. small, medium)
        -b N        batch size (default: chosen for the device)
        -f          fast: greedy decoding (beam 1), a little less accurate
        -N          no speaker separation (no token needed)

      Each transcription lands in its own directory named for the session.
      USAGE
        exit 1
      }

      # Longest common prefix of the basenames — so three clips named
      # "7.28.26 - 1", "- 2", "- 3" yield a session called "7.28.26".
      common_name() {
        local first="" cand="" f b i
        for f in "$@"; do
          b="$(basename "''${f%.*}")"
          if [ -z "$first" ]; then
            first="$b"; cand="$b"; continue
          fi
          i=0
          while [ "$i" -lt "''${#cand}" ] && [ "$i" -lt "''${#b}" ] \
            && [ "''${cand:$i:1}" = "''${b:$i:1}" ]; do
            i=$((i + 1))
          done
          cand="''${cand:0:$i}"
        done
        cand="$(printf '%s' "$cand" | sed -E 's/[[:space:]_.-]+$//')"
        # An empty or purely numeric prefix — "1.mp3", "2.mp3" — tells us
        # nothing about the session. The containing directory does.
        case "$cand" in
          *[!0-9]*) : ;;       # holds a non-digit: a real name, keep it
          *) cand="" ;;        # empty or all digits: uninformative
        esac
        if [ -z "$cand" ]; then
          cand="$(basename "$(cd "$(dirname "$1")" && pwd)")"
        fi
        case "$cand" in
          "" | "/" | ".") cand="session" ;;
        esac
        printf '%s' "$cand"
      }

      n_speakers=""
      combine=0
      keep=0
      verbose=0
      outname=""
      apply_target=""
      want_device="auto"
      model_name="${model}"
      batch_override=""
      fast=0
      diarize=1
      while getopts ":n:o:a:d:m:b:ckvfNh" opt; do
        case "$opt" in
          a) apply_target="$OPTARG" ;;
          d) want_device="$OPTARG" ;;
          m) model_name="$OPTARG" ;;
          b) batch_override="$OPTARG" ;;
          f) fast=1 ;;
          N) diarize=0 ;;
          n) n_speakers="$OPTARG" ;;
          o) outname="$OPTARG" ;;
          c) combine=1 ;;
          k) keep=1 ;;
          v) verbose=1 ;;
          *) usage ;;
        esac
      done
      shift $((OPTIND - 1))

      # ── APPLY NAMES: a finished session, no audio, no models ───────────
      apply_names() {
        local target="$1" dir name sheet
        if [ -d "$target" ]; then
          dir="$(cd "$target" && pwd)"
          name="$(basename "$dir")"
        elif [ -f "$target" ]; then
          dir="$(cd "$(dirname "$target")" && pwd)"
          name="$(basename "$target")"
          name="''${name%.transcript.md}"; name="''${name%.speakers}"
          name="''${name%.raw.json}"; name="''${name%.raw.srt}"
          name="''${name%.json}"; name="''${name%.srt}"
        else
          echo "!! no such session: $target" >&2
          exit 1
        fi
        sheet="$dir/$name.speakers"
        if [ ! -f "$sheet" ]; then
          echo "!! no sheet $sheet — is $dir a transcribe session?" >&2
          exit 1
        fi
        # First application: keep the SPEAKER_nn originals, once, forever.
        if [ ! -f "$dir/$name.raw.json" ]; then
          if [ ! -f "$dir/$name.json" ]; then
            echo "!! no $name.json in $dir" >&2
            exit 1
          fi
          cp "$dir/$name.json" "$dir/$name.raw.json"
          if [ -f "$dir/$name.srt" ]; then
            cp "$dir/$name.srt" "$dir/$name.raw.srt"
          fi
        fi
        if ! grep -qE '^[^#=]+=[[:space:]]*[^[:space:]]' "$sheet"; then
          echo "!! $sheet has no names filled in yet (lines like SPEAKER_00=Alice)" >&2
          exit 1
        fi
        echo ":: applying names to $name"
        python3 ${applyNames} "$dir/$name.raw.json" "$dir/$name.raw.srt" \
          "$sheet" "$dir/$name.json" "$dir/$name.srt"
        python3 ${formatter} "$dir/$name.raw.json" "$dir/$name.transcript.md" \
          "$name" "$sheet" "$( [ -f "$dir/$name.clips.tsv" ] && echo "$dir/$name.clips.tsv" )" "$sheet"
      }
      if [ -n "$apply_target" ]; then
        apply_names "$apply_target"
        exit 0
      fi

      [ $# -gt 0 ] || usage

      speaker_args=()
      case "$n_speakers" in
        "")
          : ;;
        *[!0-9-]*)
          echo "!! -n wants a number or a MIN-MAX range, got: $n_speakers" >&2
          exit 1 ;;
        *-*)
          lo="''${n_speakers%%-*}"
          hi="''${n_speakers##*-}"
          if [ -z "$lo" ] || [ -z "$hi" ]; then
            echo "!! malformed range: $n_speakers (want e.g. 5-14)" >&2
            exit 1
          fi
          speaker_args=(--min_speakers "$lo" --max_speakers "$hi") ;;
        *)
          speaker_args=(--min_speakers "$n_speakers" --max_speakers "$n_speakers") ;;
      esac

      # ── The token: read at runtime, never written into the Nix store ──
      no_token() {
        cat >&2 <<NOTOKEN
      !! No Hugging Face token found, and speaker separation needs one.

         The pyannote diarization models are gated. One-time setup:
           1. Make a free account at huggingface.co
           2. Accept the terms on the page of ${diarizeModel}
           3. Settings -> Access Tokens -> New token -> Read
           4. printf '%s' 'hf_xxxx' > $token_file && chmod 600 $token_file
         (On this setup that file is a sops secret; on a host without it,
         place it by hand as above.)  -N transcribes without speakers.
      NOTOKEN
        exit 1
      }

      token=""
      token_file="''${XDG_CONFIG_HOME:-$HOME/.config}/whisperx/token"
      if [ "$diarize" -eq 1 ]; then
        if [ -n "''${HF_TOKEN:-}" ]; then
          token="$HF_TOKEN"
        elif [ -r "$token_file" ] && [ -s "$token_file" ]; then
          token="$(tr -d '[:space:]' < "$token_file")"
        fi
        [ -n "$token" ] || no_token
      fi

      lang_args=( ${langArgs} )

      # Keep every downloaded model in one predictable, cacheable place.
      HF_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/whisperx"
      export HF_HOME
      mkdir -p "$HF_HOME"

      # So WhisperX's prints reach the filter the moment they happen rather
      # than sitting in a 4KB buffer for the length of the whole run.
      export PYTHONUNBUFFERED=1

      # ── Choose the engine: GPU if one can really be used, else CPU ─────
      cpu_env="${cpuEnv}"
      gpu_env="${lib.optionalString cfg.gpu.enable "${gpuEnv}"}"

      engine="$cpu_env"
      device=cpu
      compute=int8
      batch=8
      threads="$(nproc)"
      gpu_why=""

      # Best usable NVIDIA card: compute capability >= 7.0, >= 4 GB, most
      # memory wins. Sets gpu_index gpu_name gpu_mem; else gpu_why.
      find_gpu() {
        local smi="" idx name mem cap best=0
        if command -v nvidia-smi >/dev/null 2>&1; then
          smi="$(command -v nvidia-smi)"
        elif [ -x /run/current-system/sw/bin/nvidia-smi ]; then
          smi=/run/current-system/sw/bin/nvidia-smi
        else
          gpu_why="no nvidia-smi: no NVIDIA driver on this host"
          return 1
        fi
        local listing
        if ! listing="$("$smi" --query-gpu=index,name,memory.total,compute_cap \
          --format=csv,noheader,nounits 2>&1)"; then
          gpu_why="nvidia-smi failed: $(printf '%s' "$listing" | head -n1)"
          return 1
        fi
        while IFS=, read -r idx name mem cap; do
          idx="$(printf '%s' "$idx" | tr -d '[:space:]')"
          mem="$(printf '%s' "$mem" | tr -d '[:space:]')"
          cap="$(printf '%s' "$cap" | tr -d '[:space:]')"
          name="$(printf '%s' "$name" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
          case "$mem$cap" in *[!0-9.]* | "") continue ;; esac
          if [ "''${cap%%.*}" -ge 7 ] && [ "$mem" -ge 4000 ] && [ "$mem" -gt "$best" ]; then
            best="$mem"; gpu_index="$idx"; gpu_name="$name"; gpu_mem="$mem"
          fi
        done <<< "$listing"
        if [ "$best" -eq 0 ]; then
          gpu_why="no NVIDIA card with compute capability >= 7.0 and >= 4 GB"
          return 1
        fi
      }

      if [ "$want_device" != cpu ]; then
        if [ -z "$gpu_env" ]; then
          gpu_why="this host's transcribe was built without the CUDA engine (transcribe.gpu.enable)"
        elif find_gpu; then
          probe="$(CUDA_DEVICE_ORDER=PCI_BUS_ID CUDA_VISIBLE_DEVICES="$gpu_index" \
            LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
            "$gpu_env/bin/python" -c '
      import sys, torch, ctranslate2
      ok = torch.cuda.is_available() and ctranslate2.get_cuda_device_count() > 0
      sys.exit(0 if ok else 1)
      ' 2>&1)" && probe_ok=1 || probe_ok=0
          if [ "$probe_ok" -eq 1 ]; then
            engine="$gpu_env"
            device=cuda
            compute=float16
            if [ "$gpu_mem" -ge 12000 ]; then batch=24
            elif [ "$gpu_mem" -ge 7000 ]; then batch=16
            else batch=8; fi
            export CUDA_DEVICE_ORDER=PCI_BUS_ID
            export CUDA_VISIBLE_DEVICES="$gpu_index"
            export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
          else
            gpu_why="CUDA would not start on $gpu_name: $(printf '%s' "$probe" | tail -n1)"
          fi
        fi
        if [ "$device" = cpu ] && [ "$want_device" = cuda ]; then
          echo "!! -d cuda asked for, but: $gpu_why" >&2
          exit 1
        fi
      fi
      [ -z "$batch_override" ] || batch="$batch_override"

      if [ "$device" = cuda ]; then
        echo ":: engine: GPU — $gpu_name, $((gpu_mem / 1024)) GB, float16, batch $batch"
      else
        echo ":: engine: CPU — $threads threads, int8, batch $batch''${gpu_why:+  (GPU not used: $gpu_why)}"
      fi
      echo "   model: $model_name$([ "$fast" -eq 1 ] && echo ', fast (beam 1)')$([ "$diarize" -eq 0 ] && echo ', no speakers')"

      # Prove the speaker model is reachable BEFORE spending hours on audio.
      if [ "$diarize" -eq 1 ]; then
        HF_TOKEN="$token" "$engine/bin/python" -I ${preflight} ${diarizeModel} \
          || exit 1
      fi

      # ── One transcription: audio in, a populated session directory out ──
      # $1 audio  $2 session dir  $3 session name  $4 clips manifest or ""
      run_one() {
        local audio="$1" outdir="$2" name="$3" clips="''${4:-}"
        local abase work duration ext
        local wx

        abase="$(basename "''${audio%.*}")"
        mkdir -p "$outdir"
        work="$(mktemp -d)"

        duration="$(ffprobe -v error -show_entries format=duration \
          -of default=nw=1:nk=1 "$audio" 2>/dev/null || true)"

        wx=("$engine/bin/whisperx" "$audio"
          --model "$model_name"
          "''${lang_args[@]}"
          --device "$device"
          --compute_type "$compute"
          --batch_size "$batch"
          --threads "$threads"
          --print_progress True
          --output_format all
          --output_dir "$work")
        if [ "$fast" -eq 1 ]; then
          wx+=(--beam_size 1)
        fi
        if [ "$diarize" -eq 1 ]; then
          wx+=(--diarize --diarize_model ${diarizeModel} --hf_token "$token"
            "''${speaker_args[@]}")
        fi

        if ! "''${wx[@]}" 2>&1 \
          | tee "$work/engine.log" \
          | python3 ${progress} "$duration" "$verbose"; then
          cp "$work/engine.log" "$outdir/$name.engine.log"
          echo "" >&2
          echo "!! The engine stopped with an error. Its last words:" >&2
          tail -n 15 "$work/engine.log" | sed 's/^/   | /' >&2
          if grep -qiE 'GatedRepoError|401|403|gated' "$work/engine.log"; then
            echo "   -> looks like the Hugging Face token or the model terms (see above)." >&2
          fi
          if grep -qiE 'out of memory|CUDA.*memory' "$work/engine.log"; then
            echo "   -> GPU memory: try a smaller batch (-b 4) or -d cpu." >&2
          fi
          echo "   full log: $outdir/$name.engine.log" >&2
          rm -rf "$work"
          exit 1
        fi

        if [ "$diarize" -eq 1 ]; then
          if ! python3 ${labelCheck} "$work/$abase.json" "''${n_speakers%%-*}"; then
            cp "$work/engine.log" "$outdir/$name.engine.log"
            echo "   full log: $outdir/$name.engine.log" >&2
            rm -rf "$work"
            exit 1
          fi
        fi

        # A new run makes new labels: an old filled-in sheet no longer fits.
        if [ -f "$outdir/$name.speakers" ] \
          && grep -qE '^[^#=]+=[[:space:]]*[^[:space:]]' "$outdir/$name.speakers"; then
          mv "$outdir/$name.speakers" "$outdir/$name.speakers.prev"
          echo "   (an earlier filled-in sheet is kept as $name.speakers.prev)"
        fi
        rm -f "$outdir/$name.raw.json" "$outdir/$name.raw.srt"

        python3 ${formatter} \
          "$work/$abase.json" \
          "$outdir/$name.transcript.md" \
          "$name" \
          "$outdir/$name.speakers" \
          "$clips"

        for ext in srt json; do
          if [ -f "$work/$abase.$ext" ]; then
            cp "$work/$abase.$ext" "$outdir/$name.$ext"
          fi
        done

        if [ "$diarize" -eq 1 ]; then
          echo "   next: fill in $name.speakers, then:  transcribe -a '$outdir'"
        fi
        rm -rf "$work"
      }

      if [ "$combine" -eq 1 ]; then
        # ── One session, delivered in clips ──────────────────────────────
        # Natural sort, so "- 10" follows "- 9" rather than "- 1".
        mapfile -t clips_in < <(printf '%s\n' "$@" | sort -V)

        for f in "''${clips_in[@]}"; do
          if [ ! -f "$f" ]; then
            echo "!! no such file: $f" >&2
            exit 1
          fi
        done

        name="$outname"
        if [ -z "$name" ]; then
          name="$(common_name "''${clips_in[@]}")"
        fi
        outdir="$(dirname "''${clips_in[0]}")/$name"
        mkdir -p "$outdir"

        combined="$outdir/$name.combined.flac"
        manifest="$outdir/$name.clips.tsv"

        echo ":: welding ''${#clips_in[@]} clips into one session: $name"

        # The concat FILTER, not the concat demuxer — it decodes each input
        # and so tolerates clips that differ in codec, sample rate, or
        # channel count, which recordings from mixed sources usually do.
        # 16 kHz mono is exactly what Whisper and pyannote consume anyway.
        ff_args=()
        filter=""
        i=0
        : > "$manifest"
        offset=0
        for f in "''${clips_in[@]}"; do
          ff_args+=(-i "$f")
          filter+="[$i:a]"
          i=$((i + 1))
          printf '%s\t%s\n' "$offset" "$(basename "$f")" >> "$manifest"
          d="$(ffprobe -v error -show_entries format=duration \
            -of default=nw=1:nk=1 "$f" 2>/dev/null || echo 0)"
          offset="$(python3 -c "print(f'{$offset + ($d or 0):.3f}')")"
        done
        filter+="concat=n=$i:v=0:a=1[out]"

        # Malformed mp3 frames make ffmpeg complain loudly ("Header missing",
        # "Error submitting packet to decoder") while discarding only that
        # packet and resyncing — almost always harmless. So rather than
        # silence the warnings, we check the arithmetic and say plainly
        # whether anything was actually lost, BEFORE committing hours to it.
        ffmpeg -v error -y "''${ff_args[@]}" -filter_complex "$filter" \
          -map "[out]" -ar 16000 -ac 1 -c:a flac "$combined"

        actual="$(ffprobe -v error -show_entries format=duration \
          -of default=nw=1:nk=1 "$combined" 2>/dev/null || echo 0)"
        python3 ${driftCheck} "$offset" "$actual"

        echo ":: $name"
        run_one "$combined" "$outdir" "$name" "$manifest"

        if [ "$keep" -eq 0 ]; then
          rm -f "$combined"
        else
          echo "   kept $combined"
        fi
      else
        # ── Separate sessions, one directory apiece ──────────────────────
        total=$#
        idx=0
        for f in "$@"; do
          idx=$((idx + 1))
          if [ ! -f "$f" ]; then
            echo "!! no such file: $f" >&2
            continue
          fi
          name="$outname"
          if [ -z "$name" ]; then
            name="$(basename "''${f%.*}")"
          fi
          outdir="$(dirname "$f")/$name"
          echo ":: [$idx/$total] $name"
          run_one "$f" "$outdir" "$name" ""
        done
      fi
    '';
  };
in
{
  options.transcribe.gpu = {
    enable = lib.mkEnableOption ''
      the CUDA engine for transcribe on this host. Costs one compile of
      ctranslate2 (see the header) and ~0.6 GB of downloads; without it
      transcribe is CPU-only, which is right for hosts with no NVIDIA card
    '';
    cudaArch = lib.mkOption {
      type = lib.types.str;
      default = "8.6";
      example = "7.5";
      description = ''
        CUDA architecture ctranslate2 is compiled for. 8.6 is the RTX 3060 Ti
        (Ampere). One architecture keeps the compile short; a card of another
        generation needs its own number here.
      '';
    };
  };

  config = {
    # home-manager:
    home.packages = [ transcribe ];

    # NixOS instead? swap the line above for:
    #   environment.systemPackages = [ transcribe ];

    # SOPS secret configuration using nested path
    sops.secrets."HF_Token" = {
      path = "/home/gig/.config/whisperx/token";
    };
  };
}
