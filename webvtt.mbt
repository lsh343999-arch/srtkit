///|
/// WebVTT support: the caption format browsers use in <track> elements.
/// It shares SRT's timing model but differs in the header, the dot
/// before milliseconds, optional cue identifiers, cue settings after
/// the end timestamp, and NOTE comment blocks.

///|
/// Format milliseconds as a WebVTT timestamp "HH:MM:SS.mmm".
/// Example: `format_timestamp_vtt(83456)` is `"00:01:23.456"`.
pub fn format_timestamp_vtt(ms : Int32) -> String {
  format_timestamp(ms).replace_all(old=",", new=".")
}

///|
/// Render cues as a WebVTT document. Cue numbers are omitted (WebVTT
/// identifiers are optional) and the mandatory WEBVTT header is added.
/// Example: `to_vtt(cues)` starts with the `"WEBVTT"` header followed
/// by dot-separated timestamps a browser `<track>` accepts.
pub fn to_vtt(cues : Array[Cue]) -> String {
  let buf = StringBuilder()
  buf.write_string("WEBVTT\n\n")
  for cue in cues {
    buf.write_string(format_timestamp_vtt(cue.start_ms))
    buf.write_string(" --> ")
    buf.write_string(format_timestamp_vtt(cue.end_ms))
    buf.write_string("\n")
    buf.write_string(cue.text)
    buf.write_string("\n\n")
  }
  buf.to_string()
}

///|
fn vtt_cue_from_block(block : Array[String]) -> Cue? {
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
  // The end side may carry cue settings, e.g.
  // "00:00:02.000 align:start position:0%"; only the first token is
  // the timestamp.
  let end_tokens : Array[String] = []
  for token in trim_str(sides[1]).split(" ") {
    if token.length() > 0 {
      end_tokens.push(token.to_owned())
    }
  }
  if end_tokens.length() == 0 {
    return None
  }
  guard parse_timestamp(end_tokens[0]) is Some(end_ms) else { return None }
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
/// Parse a WebVTT document. The WEBVTT header, NOTE comment blocks,
/// cue identifiers and cue settings are handled; malformed blocks are
/// skipped, matching `parse_srt`'s tolerant behaviour.
/// Example: `parse_vtt("WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nhi\n")`
/// returns one cue starting at 1000 ms.
pub fn parse_vtt(content : String) -> Array[Cue] {
  let cues : Array[Cue] = []
  let mut block : Array[String] = []
  let flush = fn() {
    if block.length() > 0 {
      let first = trim_str(block[0])
      let is_header = first == "WEBVTT" || first.has_prefix("WEBVTT ")
      let is_note = first == "NOTE" || first.has_prefix("NOTE ")
      if !is_header && !is_note {
        match vtt_cue_from_block(block) {
          Some(cue) => cues.push(cue)
          None => ()
        }
      }
      block = []
    }
  }
  for line in split_lines(content) {
    if trim_str(line).length() == 0 {
      flush()
    } else {
      block.push(line)
    }
  }
  flush()
  cues
}
