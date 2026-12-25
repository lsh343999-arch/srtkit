///|
test "cue_chars_per_second measures visible characters" {
  // 10 characters over 2 seconds = 5 chars/sec.
  let slow : @srtkit.Cue = {
    start_ms: 0,
    end_ms: 2000,
    text: "一二三四五六七八九十",
  }
  assert_eq(@srtkit.cue_chars_per_second(slow), 5)
  // 30 characters in 1 second is far too fast to read.
  let fast : @srtkit.Cue = {
    start_ms: 0,
    end_ms: 1000,
    text: "这是一句非常非常长而且显示时间又特别短的字幕观众根本来不及看完它",
  }
  assert_eq(@srtkit.cue_chars_per_second(fast) > 20, true)
  // Broken durations report 0 instead of dividing by zero.
  let broken : @srtkit.Cue = { start_ms: 1000, end_ms: 1000, text: "坏", }
  assert_eq(@srtkit.cue_chars_per_second(broken), 0)
}

///|
test "check_reading_speed flags only the fast cues" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 2000, text: "慢慢说这一句", },
    {
      start_ms: 2000,
      end_ms: 3000,
      text: "这一句塞了太多字在一秒钟里面观众完全看不过来啊",
    },
  ]
  let issues = @srtkit.check_reading_speed(cues)
  assert_eq(issues.length(), 1)
  assert_eq(issues[0].contains("cue 2"), true)
  // A generous limit clears the warning.
  assert_eq(
    @srtkit.check_reading_speed(cues, max_chars_per_second=100).length(),
    0,
  )
}

///|
test "suggest_max_chars turns duration into a character budget" {
  assert_eq(@srtkit.suggest_max_chars(2000), 40)
  assert_eq(@srtkit.suggest_max_chars(2000, max_chars_per_second=10), 20)
  assert_eq(@srtkit.suggest_max_chars(0), 1)
  assert_eq(@srtkit.suggest_max_chars(10), 1)
}

///|
test "extend_fast_cues gives fast cues more time, capped by neighbour" {
  let cues : Array[@srtkit.Cue] = [
    // 20 chars in 1s = 20 chars/sec; at a limit of 10 it needs 2s,
    // and the next cue starts at 3000, so it can have them.
    {
      start_ms: 0,
      end_ms: 1000,
      text: "一二三四五六七八九十一二三四五六七八九十",
    },
    { start_ms: 3000, end_ms: 5000, text: "这一句速度正常", },
    // 20 chars in 1s again, but boxed in by the following cue.
    {
      start_ms: 5000,
      end_ms: 6000,
      text: "一二三四五六七八九十一二三四五六七八九十",
    },
    { start_ms: 6500, end_ms: 8000, text: "下一句", },
  ]
  let fixed = @srtkit.extend_fast_cues(cues, max_chars_per_second=10)
  assert_eq(fixed[0].end_ms, 2000)
  assert_eq(@srtkit.cue_chars_per_second(fixed[0]) <= 10, true)
  assert_eq(fixed[1], cues[1])
  // Capped at the neighbour's start, never overlapping it.
  assert_eq(fixed[2].end_ms, 6500)
  assert_eq(@srtkit.validate_cues(fixed).length(), 0)
}
