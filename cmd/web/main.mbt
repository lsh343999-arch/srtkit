///|
/// Browser playground entry point. This package is compiled with
/// `moon build --target js` (see scripts/build-web.sh) and the
/// resulting script is loaded by web/index.html, which calls the
/// exported `process` function. All subtitle logic is the real
/// srtkit library; the page itself contains no reimplementation.

///|
fn parse_any(content : String) -> Array[@lib.Cue] {
  if content.trim().has_prefix("WEBVTT") {
    @lib.parse_vtt(content)
  } else if content.contains("[Events]") || content.contains("Dialogue:") {
    @lib.parse_ass(content)
  } else {
    @lib.parse_srt(content)
  }
}

///|
/// Run one playground operation on subtitle text and return the
/// result as text. `op` is one of "split", "shift", "to-srt",
/// "to-vtt", "to-ass", "merge", "normalize", "check" or "build";
/// `param` is the character limit for split and the millisecond
/// offset for shift (ignored by the other operations). Input format
/// (SRT, WebVTT or ASS) is auto-detected, except for "build", whose
/// input is plain script lines. Unparseable input returns a short
/// human-readable message instead of raising, so the page can show
/// it directly.
pub fn process(input : String, op : String, param : Int32) -> String {
  if op == "build" {
    let lines : Array[String] = []
    for
      line in input
      .replace_all(old="\r\n", new="\n")
      .replace_all(old="\r", new="\n")
      .split("\n") {
      lines.push(line.to_owned())
    }
    let cues = @lib.build_cues(lines)
    if cues.length() == 0 {
      return "（没有可生成的文案：请先在左侧输入几行文字）"
    }
    return @lib.to_srt(cues)
  }
  let cues = parse_any(input)
  if cues.length() == 0 {
    return "（没有识别到字幕：请粘贴 SRT / WebVTT / ASS 内容）"
  }
  match op {
    "split" =>
      @lib.to_srt(
        @lib.split_long_cues(cues, if param > 0 { param } else { 16 }),
      )
    "shift" => @lib.to_srt(@lib.shift_cues(cues, param))
    "to-srt" => @lib.to_srt(cues)
    "to-vtt" => @lib.to_vtt(cues)
    "to-ass" => @lib.to_ass(cues)
    "merge" => @lib.to_srt(@lib.merge_short_cues(cues))
    "normalize" => @lib.to_srt(@lib.normalize_cues(cues))
    "check" => {
      let issues = @lib.validate_cues(cues)
      let speed = @lib.check_reading_speed(cues)
      let mut report = @lib.stats_report(cues) + "\n"
      if issues.length() == 0 && speed.length() == 0 {
        report = report + "check: ok, no problems found\n"
      } else {
        for issue in issues {
          report = report + "problem: " + issue + "\n"
        }
        for issue in speed {
          report = report + "problem: " + issue + "\n"
        }
      }
      report
    }
    _ => "（未知操作：" + op + "）"
  }
}

///|
fn main {
  // The page calls `process` directly; main only proves the package
  // links as an executable and stays silent in the browser console.
  ignore(process("", "check", 0))
}
