///|
/// Runnable demo: parse an SRT document, split an over-long cue,
/// validate the timeline, generate a fresh timeline from a script,
/// then exercise WebVTT conversion, reading-speed checks, merging,
/// normalisation and statistics.
/// Run with `moon run cmd/main` from the project root.
fn main {
  let doc =
    #|1
    #|00:00:01,000 --> 00:00:09,000
    #|欢迎来到今天的节目，我们先聊聊最近很火的 AI 编程工具到底能帮普通人做什么。
    #|
    #|2
    #|00:00:09,500 --> 00:00:12,000
    #|答案是：先把一件小事做完。
    #|
  let cues = @srtkit.parse_srt(doc)
  println("parsed cues: " + cues.length().to_string())
  let split = @srtkit.split_long_cues(cues, 16)
  println("after splitting long cues at 16 chars:")
  println(@srtkit.to_srt(split))
  let issues = @srtkit.validate_cues(split)
  println("timeline issues: " + issues.length().to_string())
  println("generated timeline from a plain script:")
  let generated = @srtkit.build_cues([
    "早上好，今天也要加油。", "先完成一件小事，再谈大目标。",
    "我们明天见。",
  ])
  println(@srtkit.to_srt(generated))
  println("the same split cues as WebVTT for a browser <track>:")
  println(@srtkit.to_vtt(split))
  let messy : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 600, text: "<i>然后</i>", },
    { start_ms: 700, end_ms: 1200, text: "  我们  ", },
    { start_ms: 1300, end_ms: 2200, text: "就出发了", },
    {
      start_ms: 3000,
      end_ms: 4000,
      text: "这一句塞了太多字在一秒钟里面观众完全看不过来啊",
    },
  ]
  let cleaned = @srtkit.merge_short_cues(@srtkit.normalize_cues(messy))
  println("after normalising markup/whitespace and merging short cues:")
  println(@srtkit.to_srt(cleaned))
  let speed_issues = @srtkit.check_reading_speed(cleaned)
  println("reading-speed issues: " + speed_issues.length().to_string())
  for issue in speed_issues {
    println("  " + issue)
  }
  println("statistics for the cleaned timeline:")
  println(@srtkit.stats_report(cleaned))
}
