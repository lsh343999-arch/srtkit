# Changelog

## 0.3.0 (2026-12-27)

- ASS/SSA subtitle support (`ass.mbt`): `parse_ass` honours the
  `[Events]` `Format:` field order, keeps commas inside cue text,
  strips `{\...}` override tags, turns `\N` into newlines and
  skips `Comment:`/malformed lines; `to_ass` renders a complete
  document with `[Script Info]`, a `Default` style and `Dialogue:`
  lines; `srt_to_ass`/`ass_to_srt` convert in one call, and
  `format_timestamp_ass`/`parse_timestamp_ass` handle centisecond
  timestamps. Style policy is documented in the module header.
- CLI: `convert --to ass`, and ASS input is auto-detected for every
  subcommand. New `examples/sample.ass`.
- Browser playground (`web/index.html`): paste SRT/WebVTT/ASS, run
  split/shift/convert/merge/normalize/check/build in the page. The
  logic is the real library compiled to JavaScript
  (`cmd/web` + `scripts/build-web.sh`), not a JS reimplementation.
- Test suite grown from 45 to 54 tests with ASS coverage.

## 0.2.0 (2026-12-27)

- New command-line tool `cmd/srtkit`: `split`, `shift`, `convert`
  (SRT <-> WebVTT), `merge`, `normalize`, `check`, `stats` and
  `build` subcommands reading a file or stdin, writing to stdout or
  `-o <file>`, with `--help`, clear error messages and exit codes
  (0 ok, 1 check found problems, 2 usage/input error).
- Documentation comments with examples on every public function.
- Test suite grown from 26 to 45 tests, adding boundary coverage:
  empty input, malformed timestamps, emoji counting, hard-splitting
  a 100-character cue, negative-shift clamping, overlap validation,
  exact reading-speed limit, merge gap boundary and more.
- README gains a CLI chapter with real commands and output.

## 0.1.0 (2026-12-25)

- First release. SRT parsing/rendering tolerant of broken blocks,
  timestamp conversion (SRT and WebVTT fractions), splitting long
  cues proportionally without drift, building a timeline from plain
  text, shifting, sorting and validating cues.
- WebVTT parse/render with NOTE blocks, cue identifiers and settings.
- Reading-speed checks and extension of fast cues.
- Merging flickery short cues (Chinese joins seamlessly, English
  keeps its word boundary), markup/whitespace normalisation, and
  whole-file statistics with a human-readable report.
- Runnable demo (`moon run cmd/main`), examples, 26 tests, MIT
  license, published on mooncakes.io.
