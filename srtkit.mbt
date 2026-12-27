///|
/// A single subtitle cue. Timestamps are milliseconds from the start of
/// the media, which keeps all arithmetic exact (no floating point drift).
#derive(Eq, Debug)
pub(all) struct Cue {
  start_ms : Int32
  end_ms : Int32
  text : String
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn trim_str(s : String) -> String {
  s.trim().to_owned()
}

///|
/// Count Unicode characters (not bytes, not UTF-16 code units), so a
/// Chinese character and an emoji each count as one visible character.
/// Example: `char_count("你好😀")` is `3`.
pub fn char_count(s : String) -> Int32 {
  let mut n = 0
  for _ in s.iter() {
    n = n + 1
  }
  n
}

///|
fn parse_uint(s : String) -> Int32? {
  let t = trim_str(s)
  if t.length() == 0 {
    return None
  }
  let mut value = 0
  for c in t.iter() {
    if !is_digit(c) {
      return None
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  Some(value)
}

///|
/// Parse an SRT timestamp such as "00:01:23,456" (a dot before the
/// milliseconds is also accepted) into milliseconds.
/// Returns None for malformed input instead of raising.
/// Example: `parse_timestamp("00:01:23,456")` is `Some(83456)`.
pub fn parse_timestamp(s : String) -> Int32? {
  let parts : Array[String] = []
  for part in trim_str(s).split(":") {
    parts.push(part.to_owned())
  }
  if parts.length() != 3 {
    return None
  }
  guard parse_uint(parts[0]) is Some(hours) else { return None }
  guard parse_uint(parts[1]) is Some(minutes) else { return None }
  if minutes >= 60 {
    return None
  }
  // Seconds and milliseconds are separated by ',' in SRT, '.' in WebVTT.
  let sec_parts : Array[String] = []
  for part in parts[2].replace_all(old=".", new=",").split(",") {
    sec_parts.push(part.to_owned())
  }
  if sec_parts.length() != 2 {
    return None
  }
  guard parse_uint(sec_parts[0]) is Some(seconds) else { return None }
  if seconds >= 60 {
    return None
  }
  let ms_text = trim_str(sec_parts[1])
  guard parse_uint(ms_text) is Some(raw_ms) else { return None }
  // ",5" means 500 ms and ",45" means 450 ms in the wild; normalise by
  // the number of digits instead of rejecting short fractions.
  let millis = match ms_text.length() {
    1 => raw_ms * 100
    2 => raw_ms * 10
    3 => raw_ms
    _ => return None
  }
  Some(((hours * 60 + minutes) * 60 + seconds) * 1000 + millis)
}

///|
fn pad(num : Int32, width : Int32) -> String {
  let digits = num.to_string()
  let mut out = ""
  let mut missing = width - digits.length()
  while missing > 0 {
    out = out + "0"
    missing = missing - 1
  }
  out + digits
}

///|
/// Format milliseconds as an SRT timestamp "HH:MM:SS,mmm".
/// Negative values are clamped to zero.
/// Example: `format_timestamp(83456)` is `"00:01:23,456"`.
pub fn format_timestamp(ms : Int32) -> String {
  let total = if ms < 0 { 0 } else { ms }
  let hours = total / 3600000
  let minutes = total % 3600000 / 60000
  let seconds = total % 60000 / 1000
  let millis = total % 1000
  pad(hours, 2) +
  ":" +
  pad(minutes, 2) +
  ":" +
  pad(seconds, 2) +
  "," +
  pad(millis, 3)
}

///|
fn split_lines(content : String) -> Array[String] {
  let normalized = content
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  let lines : Array[String] = []
  for line in normalized.split("\n") {
    lines.push(line.to_owned())
  }
  lines
}

///|
fn cue_from_block(block : Array[String]) -> Cue? {
  let mut timing_index = -1
  for i in 0..<block.length() {
    if block[i].contains("-->") {
      timing_index = i
      break
    }
  }
  if timing_index < 0 {
    return None
  }
  let sides : Array[String] = []
  for side in block[timing_index].split("-->") {
    sides.push(side.to_owned())
  }
  if sides.length() != 2 {
    return None
  }
  guard parse_timestamp(sides[0]) is Some(start_ms) else { return None }
  guard parse_timestamp(sides[1]) is Some(end_ms) else { return None }
  let mut text = ""
  for i in (timing_index + 1)..<block.length() {
    if text.length() > 0 {
      text = text + "\n"
    }
    text = text + block[i]
  }
  if trim_str(text).length() == 0 {
    return None
  }
  Some({ start_ms, end_ms, text, })
}

///|
/// Parse a whole SRT document. Blocks that are malformed (missing timing
/// line, bad timestamps, empty text) are skipped, so one broken cue does
/// not lose the rest of the file. Cue numbers in the input are ignored;
/// `to_srt` renumbers from 1.
/// Example: `parse_srt("1\n00:00:01,000 --> 00:00:02,000\nhi\n")`
/// returns one cue starting at 1000 ms with text `"hi"`.
pub fn parse_srt(content : String) -> Array[Cue] {
  let cues : Array[Cue] = []
  let mut block : Array[String] = []
  for line in split_lines(content) {
    if trim_str(line).length() == 0 {
      match cue_from_block(block) {
        Some(cue) => cues.push(cue)
        None => ()
      }
      block = []
    } else {
      block.push(line)
    }
  }
  match cue_from_block(block) {
    Some(cue) => cues.push(cue)
    None => ()
  }
  cues
}

///|
/// Render cues back to an SRT document, renumbered from 1.
/// Example: rendering one cue `{ start_ms: 0, end_ms: 1000, text: "hi" }`
/// gives `"1\n00:00:00,000 --> 00:00:01,000\nhi\n\n"`.
pub fn to_srt(cues : Array[Cue]) -> String {
  let buf = StringBuilder()
  for i in 0..<cues.length() {
    let cue = cues[i]
    buf.write_string((i + 1).to_string())
    buf.write_string("\n")
    buf.write_string(format_timestamp(cue.start_ms))
    buf.write_string(" --> ")
    buf.write_string(format_timestamp(cue.end_ms))
    buf.write_string("\n")
    buf.write_string(cue.text)
    buf.write_string("\n\n")
  }
  buf.to_string()
}

///|
fn is_break_char(c : Char) -> Bool {
  c == '。' ||
  c == '！' ||
  c == '？' ||
  c == '!' ||
  c == '?' ||
  c == '；' ||
  c == ';' ||
  c == '，' ||
  c == ',' ||
  c == '、' ||
  c == ' ' ||
  c == '\n'
}

///|
/// Split text into chunks of at most `max_chars` characters, preferring
/// to break after punctuation or spaces. A single run longer than the
/// limit with no break point is hard-split so the limit always holds.
/// Example: `split_text("你好，世界。今天天气不错。", 6)` breaks
/// after punctuation into chunks of at most 6 characters.
pub fn split_text(text : String, max_chars : Int32) -> Array[String] {
  if max_chars <= 0 {
    return [text]
  }
  // First cut into segments that each end at a break character.
  let segments : Array[String] = []
  let mut segment = StringBuilder()
  for c in text.iter() {
    segment.write_char(c)
    if is_break_char(c) {
      segments.push(segment.to_string())
      segment = StringBuilder()
    }
  }
  let tail = segment.to_string()
  if tail.length() > 0 {
    segments.push(tail)
  }
  // Then greedily pack segments, hard-splitting any segment that is
  // still too long on its own.
  let chunks : Array[String] = []
  let mut current = ""
  for seg in segments {
    if char_count(seg) > max_chars {
      if current.length() > 0 {
        chunks.push(trim_str(current))
        current = ""
      }
      let mut piece = StringBuilder()
      let mut piece_len = 0
      for c in seg.iter() {
        piece.write_char(c)
        piece_len = piece_len + 1
        if piece_len >= max_chars {
          chunks.push(trim_str(piece.to_string()))
          piece = StringBuilder()
          piece_len = 0
        }
      }
      let rest = trim_str(piece.to_string())
      if rest.length() > 0 {
        current = rest
      }
    } else if char_count(current) + char_count(seg) <= max_chars {
      current = current + seg
    } else {
      chunks.push(trim_str(current))
      current = seg
    }
  }
  let last = trim_str(current)
  if last.length() > 0 {
    chunks.push(last)
  }
  // Drop chunks that became empty after trimming (e.g. lone spaces).
  let result : Array[String] = []
  for chunk in chunks {
    if chunk.length() > 0 {
      result.push(chunk)
    }
  }
  result
}

///|
/// Split every cue whose text is longer than `max_chars` into several
/// cues. The original time span is shared out in proportion to each
/// chunk's character count, and the last chunk ends exactly where the
/// original cue ended, so splitting never drifts the timeline.
/// Example: an 8-second cue of 32 characters split at 16 becomes
/// two cues of about 4 seconds each, ending where the original ended.
pub fn split_long_cues(cues : Array[Cue], max_chars : Int32) -> Array[Cue] {
  if max_chars <= 0 {
    return cues
  }
  let result : Array[Cue] = []
  for cue in cues {
    let chunks = split_text(cue.text, max_chars)
    if chunks.length() <= 1 {
      result.push(cue)
    } else {
      let mut total_chars = 0
      for chunk in chunks {
        total_chars = total_chars + char_count(chunk)
      }
      let duration = cue.end_ms - cue.start_ms
      let mut done_chars = 0
      for i in 0..<chunks.length() {
        let start_ms = cue.start_ms + duration * done_chars / total_chars
        done_chars = done_chars + char_count(chunks[i])
        let end_ms = if i == chunks.length() - 1 {
          cue.end_ms
        } else {
          cue.start_ms + duration * done_chars / total_chars
        }
        result.push({ start_ms, end_ms, text: chunks[i], })
      }
    }
  }
  result
}

///|
/// Build a cue timeline from plain lines of text (for example a script
/// that has no timing yet). Each line is shown for
/// `max(min_duration_ms, char_count * ms_per_char)` milliseconds,
/// followed by `gap_ms` of silence. Empty lines are skipped.
/// Example: `build_cues(["早上好。", "我们明天见。"])` lays the two
/// lines back to back with a 120 ms gap between them.
pub fn build_cues(
  lines : Array[String],
  start_ms~ : Int32 = 0,
  ms_per_char~ : Int32 = 220,
  min_duration_ms~ : Int32 = 1200,
  gap_ms~ : Int32 = 120,
) -> Array[Cue] {
  let cues : Array[Cue] = []
  let mut cursor = if start_ms < 0 { 0 } else { start_ms }
  for line in lines {
    let text = trim_str(line)
    if text.length() > 0 {
      let by_chars = char_count(text) * ms_per_char
      let duration = if by_chars > min_duration_ms {
        by_chars
      } else {
        min_duration_ms
      }
      cues.push({ start_ms: cursor, end_ms: cursor + duration, text, })
      cursor = cursor + duration + gap_ms
    }
  }
  cues
}

///|
/// Shift every cue by `offset_ms` (negative shifts earlier). Times are
/// clamped at zero and a cue never ends before it starts.
/// Example: `shift_cues(cues, 500)` delays every cue by half a
/// second; `shift_cues(cues, -500)` brings them earlier.
pub fn shift_cues(cues : Array[Cue], offset_ms : Int32) -> Array[Cue] {
  let result : Array[Cue] = []
  for cue in cues {
    let start_ms = cue.start_ms + offset_ms
    let clamped_start = if start_ms < 0 { 0 } else { start_ms }
    let end_ms = cue.end_ms + offset_ms
    let clamped_end = if end_ms < clamped_start {
      clamped_start
    } else {
      end_ms
    }
    result.push({
      start_ms: clamped_start,
      end_ms: clamped_end,
      text: cue.text,
    })
  }
  result
}

///|
/// Return the cues sorted by start time (stable for equal starts).
/// Example: cues starting at 2000, 0 and 1000 ms come back in
/// 0, 1000, 2000 order.
pub fn sort_cues(cues : Array[Cue]) -> Array[Cue] {
  let result : Array[Cue] = []
  for cue in cues {
    result.push(cue)
  }
  // Insertion sort: cue lists are small and often nearly sorted.
  for i in 1..<result.length() {
    let mut j = i
    while j > 0 && result[j - 1].start_ms > result[j].start_ms {
      let tmp = result[j - 1]
      result[j - 1] = result[j]
      result[j] = tmp
      j = j - 1
    }
  }
  result
}

///|
/// Check a cue list for common timeline problems and return one
/// human-readable message per problem (empty array means clean):
/// non-positive duration, empty text, out-of-order or overlapping cues.
/// Example: a cue ending before it starts yields
/// `"cue 1: end is not after start"`.
pub fn validate_cues(cues : Array[Cue]) -> Array[String] {
  let issues : Array[String] = []
  for i in 0..<cues.length() {
    let cue = cues[i]
    let label = "cue " + (i + 1).to_string()
    if cue.end_ms <= cue.start_ms {
      issues.push(label + ": end is not after start")
    }
    if trim_str(cue.text).length() == 0 {
      issues.push(label + ": empty text")
    }
    if i > 0 {
      let prev = cues[i - 1]
      if cue.start_ms < prev.start_ms {
        issues.push(label + ": starts before previous cue")
      } else if cue.start_ms < prev.end_ms {
        issues.push(label + ": overlaps previous cue")
      }
    }
  }
  issues
}

///|
/// Total span covered by the cues in milliseconds (0 for an empty list).
/// Example: cues covering 1s-3s and 5s-9s have `span_ms` 8000.
pub fn span_ms(cues : Array[Cue]) -> Int32 {
  if cues.length() == 0 {
    return 0
  }
  let mut earliest = cues[0].start_ms
  let mut latest = cues[0].end_ms
  for cue in cues {
    if cue.start_ms < earliest {
      earliest = cue.start_ms
    }
    if cue.end_ms > latest {
      latest = cue.end_ms
    }
  }
  latest - earliest
}
