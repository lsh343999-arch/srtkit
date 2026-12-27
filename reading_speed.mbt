///|
/// Reading-speed checks. A subtitle can be perfectly timed and still
/// be unreadable if too many characters flash by too quickly; common
/// guidelines put comfortable reading at roughly 15-20 Chinese
/// characters (or ~40 Latin characters) per second.

///|
/// Reading speed of one cue in visible characters per second, rounded
/// to the nearest integer. Returns 0 for non-positive durations so a
/// broken cue does not look infinitely fast here; `validate_cues`
/// reports the broken duration itself.
/// Example: 20 characters shown for 1000 ms reads at 20 chars/sec.
pub fn cue_chars_per_second(cue : Cue) -> Int32 {
  let duration = cue.end_ms - cue.start_ms
  if duration <= 0 {
    return 0
  }
  // Round half up with integer arithmetic: (chars * 1000 + dur/2) / dur.
  (char_count(cue.text) * 1000 + duration / 2) / duration
}

///|
/// Report every cue that reads faster than `max_chars_per_second`
/// (default 20). Messages follow the same "cue N: ..." shape as
/// `validate_cues`, so both lists can be shown together.
/// Example: 30 characters in one second is reported as
/// `"cue 1: reads at 30 chars/sec, over the limit of 20"`.
pub fn check_reading_speed(
  cues : Array[Cue],
  max_chars_per_second~ : Int32 = 20,
) -> Array[String] {
  let issues : Array[String] = []
  for i in 0..<cues.length() {
    let speed = cue_chars_per_second(cues[i])
    if speed > max_chars_per_second {
      issues.push(
        "cue " +
        (i + 1).to_string() +
        ": reads at " +
        speed.to_string() +
        " chars/sec, over the limit of " +
        max_chars_per_second.to_string(),
      )
    }
  }
  issues
}

///|
/// How many characters fit comfortably in a cue of `duration_ms` at
/// the given reading speed. Feed the result to `split_long_cues` as
/// its `max_chars` to split by readability instead of a fixed length:
/// short cues get split harder than long ones.
/// Example: `suggest_max_chars(2000)` is `40` at the default limit.
pub fn suggest_max_chars(
  duration_ms : Int32,
  max_chars_per_second~ : Int32 = 20,
) -> Int32 {
  if duration_ms <= 0 || max_chars_per_second <= 0 {
    return 1
  }
  let chars = duration_ms * max_chars_per_second / 1000
  if chars < 1 {
    1
  } else {
    chars
  }
}

///|
/// Give fast cues more screen time: extend each cue's end until it
/// reads at or below the limit. Extension never crosses the next
/// cue's start, so a cue boxed in by its neighbour may stay fast;
/// `check_reading_speed` still reports those. Note that splitting a
/// fast cue does not help on its own, because proportional splitting
/// keeps every piece at the same characters-per-second.
/// Example: 30 characters in 500 ms extends to 1500 ms when the
/// next cue does not start sooner.
pub fn extend_fast_cues(
  cues : Array[Cue],
  max_chars_per_second~ : Int32 = 20,
) -> Array[Cue] {
  let result : Array[Cue] = []
  for i in 0..<cues.length() {
    let cue = cues[i]
    if max_chars_per_second <= 0 ||
      cue_chars_per_second(cue) <= max_chars_per_second {
      result.push(cue)
    } else {
      // Milliseconds needed for this many characters at the limit,
      // rounded up so the result is never still over the limit.
      let needed = (char_count(cue.text) * 1000 + max_chars_per_second - 1) /
        max_chars_per_second
      let mut new_end = cue.start_ms + needed
      if i + 1 < cues.length() && new_end > cues[i + 1].start_ms {
        new_end = cues[i + 1].start_ms
      }
      if new_end < cue.end_ms {
        new_end = cue.end_ms
      }
      result.push({ start_ms: cue.start_ms, end_ms: new_end, text: cue.text, })
    }
  }
  result
}
