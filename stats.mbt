///|
/// Whole-file statistics: a quick health report for a subtitle file
/// before publishing, e.g. "412 cues, average 2.1s each, 9 cues read
/// faster than 20 chars/sec".

///|
#derive(Eq, Debug)
pub(all) struct CueStats {
  cue_count : Int32
  total_chars : Int32
  total_duration_ms : Int32
  avg_duration_ms : Int32
  max_chars_per_second : Int32
  fast_cue_count : Int32
  span_ms : Int32
}

///|
/// Summarise a cue list. `fast_cue_count` counts cues reading faster
/// than `max_chars_per_second` (default 20), matching
/// `check_reading_speed`. An empty list yields all zeros.
/// Example: `cue_stats(cues).fast_cue_count` counts cues reading
/// faster than 20 chars/sec.
pub fn cue_stats(
  cues : Array[Cue],
  max_chars_per_second~ : Int32 = 20,
) -> CueStats {
  let mut total_chars = 0
  let mut total_duration = 0
  let mut max_speed = 0
  let mut fast = 0
  for cue in cues {
    total_chars = total_chars + char_count(cue.text)
    let duration = cue.end_ms - cue.start_ms
    if duration > 0 {
      total_duration = total_duration + duration
    }
    let speed = cue_chars_per_second(cue)
    if speed > max_speed {
      max_speed = speed
    }
    if speed > max_chars_per_second {
      fast = fast + 1
    }
  }
  let count = cues.length()
  {
    cue_count: count,
    total_chars,
    total_duration_ms: total_duration,
    avg_duration_ms: if count == 0 {
      0
    } else {
      total_duration / count
    },
    max_chars_per_second: max_speed,
    fast_cue_count: fast,
    span_ms: span_ms(cues),
  }
}

///|
/// Render `cue_stats` as a short human-readable report, suitable for
/// printing in a command-line tool or pasting into a review note.
/// Example output starts with `"cues: 2"` and ends with the total
/// span in milliseconds.
pub fn stats_report(
  cues : Array[Cue],
  max_chars_per_second~ : Int32 = 20,
) -> String {
  let stats = cue_stats(cues, max_chars_per_second~)
  let buf = StringBuilder()
  buf.write_string("cues: " + stats.cue_count.to_string() + "\n")
  buf.write_string("total chars: " + stats.total_chars.to_string() + "\n")
  buf.write_string(
    "avg duration: " + stats.avg_duration_ms.to_string() + " ms\n",
  )
  buf.write_string(
    "max reading speed: " +
    stats.max_chars_per_second.to_string() +
    " chars/sec\n",
  )
  buf.write_string(
    "cues over " +
    max_chars_per_second.to_string() +
    " chars/sec: " +
    stats.fast_cue_count.to_string() +
    "\n",
  )
  buf.write_string("span: " + stats.span_ms.to_string() + " ms")
  buf.to_string()
}
