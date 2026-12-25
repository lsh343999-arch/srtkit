///|
test "cue_stats summarises counts, durations and speed" {
  let cues : Array[@srtkit.Cue] = [
    // 5 chars over 2s.
    { start_ms: 0, end_ms: 2000, text: "一二三四五", },
    // 30 chars over 1s: the one fast cue.
    {
      start_ms: 2000,
      end_ms: 3000,
      text: "一二三四五六七八九十一二三四五六七八九十一二三四五六七八九十",
    },
    // 4 chars over 1s.
    { start_ms: 4000, end_ms: 5000, text: "最后一句", },
  ]
  let stats = @srtkit.cue_stats(cues)
  assert_eq(stats.cue_count, 3)
  assert_eq(stats.total_chars, 39)
  assert_eq(stats.total_duration_ms, 4000)
  assert_eq(stats.avg_duration_ms, 1333)
  assert_eq(stats.max_chars_per_second, 30)
  assert_eq(stats.fast_cue_count, 1)
  assert_eq(stats.span_ms, 5000)
}

///|
test "cue_stats and stats_report handle empty and normal input" {
  let empty = @srtkit.cue_stats([])
  assert_eq(empty.cue_count, 0)
  assert_eq(empty.avg_duration_ms, 0)
  assert_eq(empty.span_ms, 0)
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 2000, text: "你好世界", },
  ]
  let report = @srtkit.stats_report(cues)
  assert_eq(report.contains("cues: 1"), true)
  assert_eq(report.contains("avg duration: 2000 ms"), true)
  assert_eq(report.contains("cues over 20 chars/sec: 0"), true)
}
