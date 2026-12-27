///|
/// Cleanup for cues that come from other tools: stray markup tags,
/// ragged whitespace and empty cues are common in downloaded or
/// machine-generated subtitles, and players render them literally.

///|
/// Remove simple markup tags such as <i>, </i> or
/// <font color="#fff"> from text. A '<' that is not closed by a '>'
/// on the same line is kept, so "1 < 2" survives untouched.
/// Example: `strip_markup("<i>你好</i>")` is `"你好"`, and
/// `strip_markup("1 < 2")` keeps the literal `"<"`.
pub fn strip_markup(text : String) -> String {
  let buf = StringBuilder()
  let mut in_tag = false
  let mut tag_buf = StringBuilder()
  for c in text.iter() {
    if in_tag {
      if c == '>' {
        in_tag = false
        tag_buf = StringBuilder()
      } else if c == '\n' {
        // Unterminated tag: it was literal text after all.
        buf.write_string("<")
        buf.write_string(tag_buf.to_string())
        buf.write_char(c)
        in_tag = false
        tag_buf = StringBuilder()
      } else {
        tag_buf.write_char(c)
      }
    } else if c == '<' {
      in_tag = true
      tag_buf = StringBuilder()
    } else {
      buf.write_char(c)
    }
  }
  if in_tag {
    buf.write_string("<")
    buf.write_string(tag_buf.to_string())
  }
  buf.to_string()
}

///|
fn normalize_line(line : String) -> String {
  // Collapse runs of spaces/tabs (including full-width spaces) into a
  // single ASCII space and trim both ends.
  let buf = StringBuilder()
  let mut pending_space = false
  let mut wrote_any = false
  for c in line.iter() {
    if c == ' ' || c == '\t' || c == '　' {
      if wrote_any {
        pending_space = true
      }
    } else {
      if pending_space {
        buf.write_char(' ')
        pending_space = false
      }
      buf.write_char(c)
      wrote_any = true
    }
  }
  buf.to_string()
}

///|
/// Normalise cue text in place in the timeline: strip markup,
/// collapse ragged whitespace on every line, drop blank lines inside
/// a cue, and drop cues whose text becomes empty. Timestamps and cue
/// order are untouched.
/// Example: a cue with text `"<i>你好</i>  世界"` becomes `"你好 世界"`.
pub fn normalize_cues(cues : Array[Cue]) -> Array[Cue] {
  let result : Array[Cue] = []
  for cue in cues {
    let kept : Array[String] = []
    for line in split_lines(strip_markup(cue.text)) {
      let cleaned = normalize_line(line)
      if cleaned.length() > 0 {
        kept.push(cleaned)
      }
    }
    if kept.length() > 0 {
      let mut text = kept[0]
      for i in 1..<kept.length() {
        text = text + "\n" + kept[i]
      }
      result.push({ start_ms: cue.start_ms, end_ms: cue.end_ms, text, })
    }
  }
  result
}
