///|
/// Merging neighbouring cues: automatic captions and speech
/// recognition often produce a stream of very short cues ("然后",
/// "我们", "就出发了") that flicker on screen. Merging short
/// neighbours into one readable line is the counterpart of
/// `split_long_cues`.

///|
fn is_ascii_word_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
}

///|
fn last_char(s : String) -> Char? {
  let mut found : Char? = None
  for c in s.iter() {
    found = Some(c)
  }
  found
}

///|
fn first_char(s : String) -> Char? {
  for c in s.iter() {
    return Some(c)
  }
  None
}

///|
/// Join two cue texts the way a reader would expect: a space is
/// inserted only between two Latin word characters, so Chinese text
/// joins seamlessly ("然后" + "我们" = "然后我们") while English
/// keeps its word boundary ("hello" + "world" = "hello world").
/// Existing trailing/leading whitespace is normalised away first.
/// Example: `join_cue_text("hello", "world")` is `"hello world"`,
/// while `join_cue_text("然后", "我们")` is `"然后我们"`.
pub fn join_cue_text(left : String, right : String) -> String {
  let a = trim_str(left)
  let b = trim_str(right)
  if a.length() == 0 {
    return b
  }
  if b.length() == 0 {
    return a
  }
  match (last_char(a), first_char(b)) {
    (Some(x), Some(y)) if is_ascii_word_char(x) && is_ascii_word_char(y) =>
      a + " " + b
    _ => a + b
  }
}

///|
/// Merge adjacent cues while both conditions hold: the silence gap
/// between them is at most `max_gap_ms` (default 400) and the merged
/// text stays within `max_chars` characters (default 24). A merged
/// cue spans from the first cue's start to the last cue's end.
/// Cues are processed in the given order; sort first if needed.
/// Example: "然后" (0-600 ms) and "我们" (700-1200 ms) merge into
/// one cue "然后我们" spanning 0-1200 ms.
pub fn merge_short_cues(
  cues : Array[Cue],
  max_gap_ms~ : Int32 = 400,
  max_chars~ : Int32 = 24,
) -> Array[Cue] {
  let result : Array[Cue] = []
  for cue in cues {
    if result.length() == 0 {
      result.push(cue)
    } else {
      let prev = result[result.length() - 1]
      let gap = cue.start_ms - prev.end_ms
      let joined = join_cue_text(prev.text, cue.text)
      if gap >= 0 && gap <= max_gap_ms && char_count(joined) <= max_chars {
        result[result.length() - 1] = {
          start_ms: prev.start_ms,
          end_ms: cue.end_ms,
          text: joined,
        }
      } else {
        result.push(cue)
      }
    }
  }
  result
}
