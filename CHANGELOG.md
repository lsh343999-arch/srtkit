# Changelog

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
