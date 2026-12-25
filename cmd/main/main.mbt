///|
/// Runnable demo: parse an SRT document, split an over-long cue,
/// validate the timeline, then generate a fresh timeline from a script.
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
}
