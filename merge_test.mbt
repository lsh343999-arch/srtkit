///|
test "join_cue_text spaces Latin words but not Chinese" {
  assert_eq(@srtkit.join_cue_text("hello", "world"), "hello world")
  assert_eq(
    @srtkit.join_cue_text("然后", "我们就出发了"),
    "然后我们就出发了",
  )
  assert_eq(@srtkit.join_cue_text("你好，", "世界"), "你好，世界")
  assert_eq(@srtkit.join_cue_text("  hello  ", "  world "), "hello world")
  assert_eq(@srtkit.join_cue_text("", "只有右边"), "只有右边")
  assert_eq(@srtkit.join_cue_text("只有左边", ""), "只有左边")
}

///|
test "merge_short_cues joins flickery short neighbours" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 600, text: "然后", },
    { start_ms: 700, end_ms: 1200, text: "我们", },
    { start_ms: 1300, end_ms: 2200, text: "就出发了", },
    { start_ms: 5000, end_ms: 7000, text: "这一句隔了很久才出现", },
  ]
  let merged = @srtkit.merge_short_cues(cues)
  assert_eq(merged.length(), 2)
  assert_eq(merged[0].text, "然后我们就出发了")
  assert_eq(merged[0].start_ms, 0)
  assert_eq(merged[0].end_ms, 2200)
  assert_eq(merged[1].text, "这一句隔了很久才出现")
}

///|
test "merge_short_cues respects gap and length limits" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 1000, text: "第一句比较长一些啊", },
    { start_ms: 1100, end_ms: 2000, text: "第二句也比较长一些", },
    { start_ms: 4000, end_ms: 5000, text: "隔太久", },
  ]
  // Length limit blocks the first merge (joined text would be 18).
  let by_length = @srtkit.merge_short_cues(cues, max_chars=12)
  assert_eq(by_length.length(), 3)
  // A zero gap allowance blocks merging across any silence.
  let by_gap = @srtkit.merge_short_cues(cues, max_gap_ms=0, max_chars=100)
  assert_eq(by_gap.length(), 3)
  // Overlapping cues (negative gap) are never merged.
  let overlapping : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 2000, text: "甲", },
    { start_ms: 1000, end_ms: 3000, text: "乙", },
  ]
  assert_eq(@srtkit.merge_short_cues(overlapping).length(), 2)
}
