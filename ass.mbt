///|
/// ASS/SSA support: the styled subtitle format used by fansub groups
/// and most desktop players (mpv, VLC, PotPlayer). srtkit keeps the
/// same timing model as SRT/WebVTT and converts through `Cue`.
///
/// Style policy (explicit, because ASS carries far more than timing):
/// - Parsing keeps only start, end and text. Override blocks such as
///   `{\pos(100,200)\fad(200,200)}` are stripped, `\N`/`\n` become
///   newlines and `\h` becomes a space. A `{...}` block that does not
///   start with a backslash is literal text and is kept.
/// - Rendering emits a standard header (`[Script Info]`,
///   `[V4+ Styles]` with one `Default` style, `[Events]`) and one
///   `Dialogue:` line per cue; newlines become `\N` and literal
///   braces are escaped as `\{`/`\}` so they survive a round-trip.
/// - ASS timestamps have centisecond precision, so rendering drops
///   the last millisecond digit (truncation, never rounding up into
///   the next cue).

///|
/// Format milliseconds as an ASS timestamp "H:MM:SS.cc".
/// Negative values are clamped to zero; the final millisecond digit
/// is truncated because ASS only stores centiseconds.
/// Example: `format_timestamp_ass(83456)` is `"0:01:23.45"`.
pub fn format_timestamp_ass(ms : Int32) -> String {
  let total = if ms < 0 { 0 } else { ms }
  let hours = total / 3600000
  let minutes = total % 3600000 / 60000
  let seconds = total % 60000 / 1000
  let centis = total % 1000 / 10
  hours.to_string() +
  ":" +
  pad(minutes, 2) +
  ":" +
  pad(seconds, 2) +
  "." +
  pad(centis, 2)
}

///|
/// Parse an ASS timestamp such as "0:01:23.45" into milliseconds.
/// Returns None for malformed input instead of raising.
/// Example: `parse_timestamp_ass("0:01:23.45")` is `Some(83450)`.
pub fn parse_timestamp_ass(s : String) -> Int32? {
  // ASS "H:MM:SS.cc" is exactly the shape parse_timestamp accepts:
  // colon-separated fields and a two-digit fraction worth tens of ms.
  parse_timestamp(s)
}

///|
/// Strip ASS override blocks (`{\...}`) from cue text. A `{...}`
/// block whose content does not start with a backslash is literal
/// text and kept; an unterminated block is kept literally too, so
/// parsing never silently eats visible characters.
/// Example: `strip_ass_tags("{\\pos(1,2)}你好{注}")` is `"你好{注}"`.
pub fn strip_ass_tags(text : String) -> String {
  let buf = StringBuilder()
  let chars : Array[Char] = []
  for c in text.iter() {
    chars.push(c)
  }
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' && i + 1 < chars.length() && chars[i + 1] == '\\' {
      // Override block: skip to the closing brace if there is one.
      let mut j = i + 2
      while j < chars.length() && chars[j] != '}' {
        j = j + 1
      }
      if j < chars.length() {
        i = j + 1
      } else {
        buf.write_char(chars[i])
        i = i + 1
      }
    } else if chars[i] == '\\' &&
      i + 1 < chars.length() &&
      (chars[i + 1] == '{' || chars[i + 1] == '}') {
      // Escaped literal brace written by to_ass.
      buf.write_char(chars[i + 1])
      i = i + 2
    } else {
      buf.write_char(chars[i])
      i = i + 1
    }
  }
  buf.to_string()
}

///|
fn ass_text_to_plain(text : String) -> String {
  strip_ass_tags(text)
  .replace_all(old="\\N", new="\n")
  .replace_all(old="\\n", new="\n")
  .replace_all(old="\\h", new=" ")
}

///|
fn plain_text_to_ass(text : String) -> String {
  let buf = StringBuilder()
  for c in text.iter() {
    match c {
      '\n' => buf.write_string("\\N")
      '{' => buf.write_string("\\{")
      '}' => buf.write_string("\\}")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn split_first_commas(line : String, count : Int32) -> Array[String] {
  // Split at the first `count` commas only; the remainder (the cue
  // text, which may itself contain commas) stays in one piece.
  let fields : Array[String] = []
  let buf = StringBuilder()
  let mut splits = 0
  for c in line.iter() {
    if c == ',' && splits < count {
      fields.push(buf.to_string())
      buf.reset()
      splits = splits + 1
    } else {
      buf.write_char(c)
    }
  }
  fields.push(buf.to_string())
  fields
}

///|
fn field_index(format_fields : Array[String], name : String) -> Int32 {
  for i in 0..<format_fields.length() {
    if trim_str(format_fields[i]).to_lower() == name {
      return i
    }
  }
  -1
}

///|
/// Parse an ASS/SSA document into cues. The `[Events]` `Format:` line
/// defines the field order (the standard order is assumed when it is
/// missing), `Dialogue:` lines become cues, `Comment:` lines and
/// malformed lines are skipped, and the text field may contain
/// commas. Styles, positions and effects are dropped by design; see
/// the module header for the exact policy.
/// Example: parsing a document whose dialogue line is
/// `Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,你好，世界`
/// returns one cue from 1000 to 2500 ms with text `"你好，世界"`.
pub fn parse_ass(content : String) -> Array[Cue] {
  let cues : Array[Cue] = []
  let mut format_fields : Array[String] = [
    "Layer", "Start", "End", "Style", "Name", "MarginL", "MarginR", "MarginV", "Effect",
    "Text",
  ]
  let mut in_events = false
  let mut saw_section = false
  for raw_line in split_lines(content) {
    let line = trim_str(raw_line)
    if line.has_prefix("[") && line.has_suffix("]") {
      saw_section = true
      in_events = line.to_lower() == "[events]"
    } else if line.to_lower().has_prefix("format:") && in_events {
      let fields : Array[String] = []
      for field in line[7:].split(",") {
        fields.push(field.to_owned())
      }
      if fields.length() >= 3 {
        format_fields = fields
      }
    } else if line.to_lower().has_prefix("dialogue:") &&
      (!saw_section || in_events) {
      let start_idx = field_index(format_fields, "start")
      let end_idx = field_index(format_fields, "end")
      let text_idx = field_index(format_fields, "text")
      if start_idx < 0 || end_idx < 0 || text_idx < 0 {
        continue
      }
      let fields = split_first_commas(
        line[9:].to_owned(),
        format_fields.length() - 1,
      )
      if fields.length() != format_fields.length() {
        continue
      }
      guard parse_timestamp_ass(fields[start_idx]) is Some(start_ms) else {
        continue
      }
      guard parse_timestamp_ass(fields[end_idx]) is Some(end_ms) else {
        continue
      }
      let text = ass_text_to_plain(trim_str(fields[text_idx]))
      if trim_str(text).length() == 0 {
        continue
      }
      cues.push({ start_ms, end_ms, text, })
    }
    // Comment: lines and everything outside [Events] are ignored.
  }
  cues
}

///|
/// Render cues as a complete ASS document with a standard header:
/// `[Script Info]`, one `Default` style in `[V4+ Styles]`, and one
/// `Dialogue:` line per cue in `[Events]`. The result opens directly
/// in mpv/VLC/PotPlayer and round-trips through `parse_ass`.
/// Example: `to_ass(cues)` contains the line
/// `Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,你好` for a cue
/// from 1000 to 2500 ms with text `"你好"`.
pub fn to_ass(cues : Array[Cue]) -> String {
  let buf = StringBuilder()
  buf.write_string("[Script Info]\n")
  buf.write_string("Title: srtkit subtitles\n")
  buf.write_string("ScriptType: v4.00+\n")
  buf.write_string("PlayResX: 1920\n")
  buf.write_string("PlayResY: 1080\n")
  buf.write_string("WrapStyle: 0\n")
  buf.write_string("ScaledBorderAndShadow: yes\n\n")
  buf.write_string("[V4+ Styles]\n")
  buf.write_string(
    "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, " +
    "OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, " +
    "ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, " +
    "Alignment, MarginL, MarginR, MarginV, Encoding\n",
  )
  buf.write_string(
    "Style: Default,Arial,48,&H00FFFFFF,&H000000FF,&H00000000," +
    "&H64000000,0,0,0,0,100,100,0,0,1,2,0,2,20,20,30,1\n\n",
  )
  buf.write_string("[Events]\n")
  buf.write_string(
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, " +
    "MarginV, Effect, Text\n",
  )
  for cue in cues {
    buf.write_string("Dialogue: 0,")
    buf.write_string(format_timestamp_ass(cue.start_ms))
    buf.write_string(",")
    buf.write_string(format_timestamp_ass(cue.end_ms))
    buf.write_string(",Default,,0,0,0,,")
    buf.write_string(plain_text_to_ass(cue.text))
    buf.write_string("\n")
  }
  buf.to_string()
}

///|
/// Convert an SRT document straight to ASS (parse, then render).
/// Malformed SRT blocks are skipped, matching `parse_srt`.
/// Example: `srt_to_ass("1\n00:00:01,000 --> 00:00:02,500\n你好\n")`
/// returns an ASS document with a `Dialogue:` line for 你好.
pub fn srt_to_ass(content : String) -> String {
  to_ass(parse_srt(content))
}

///|
/// Convert an ASS document straight to SRT (parse, then render).
/// Styles and effects are dropped; see the module header.
/// Example: `ass_to_srt(doc)` returns numbered SRT blocks with
/// `HH:MM:SS,mmm` timestamps for every `Dialogue:` line in `doc`.
pub fn ass_to_srt(content : String) -> String {
  to_srt(parse_ass(content))
}
