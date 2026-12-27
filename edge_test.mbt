///|
/// Boundary tests: empty input, malformed timestamps, emoji counting,
/// clamping, exact-limit behaviour and other edges a real subtitle
/// file tends to hit.

///|
test "parse_srt of empty or whitespace input yields no cues" {
  assert_eq(@srtkit.parse_srt("").length(), 0)
  assert_eq(@srtkit.parse_srt("  \n\n\t\n").length(), 0)
  assert_eq(@srtkit.parse_srt("just some text\nno timing here").length(), 0)
}

///|
test "parse_srt keeps multi-line text and needs no trailing newline" {
  let cues = @srtkit.parse_srt(
    "1\n00:00:01,000 --> 00:00:03,000\n第一行\n第二行",
  )
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].text, "第一行\n第二行")
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 3000)
}

///|
test "parse_timestamp handles long media and rejects negatives" {
  assert_eq(@srtkit.parse_timestamp("25:00:00,000"), Some(90000000))
  assert_eq(@srtkit.parse_timestamp("1:02:03,4"), Some(3723400))
  assert_eq(@srtkit.parse_timestamp("-00:00:01,000"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:01,"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:01,00a"), None)
}

///|
test "char_count counts emoji and mixed text as visible characters" {
  assert_eq(@srtkit.char_count("😀😀😀"), 3)
  assert_eq(@srtkit.char_count("你好😀world"), 8)
  assert_eq(@srtkit.char_count("a b"), 3)
}

///|
test "split_text edges: empty, non-positive limit, emoji hard split" {
  assert_eq(@srtkit.split_text("", 16).length(), 0)
  assert_eq(@srtkit.split_text("你好世界", 0), ["你好世界"])
  let chunks = @srtkit.split_text("😀😀😀😀😀", 2)
  assert_eq(chunks.length(), 3)
  for chunk in chunks {
    assert_true(@srtkit.char_count(chunk) <= 2)
  }
}

///|
test "split_long_cues hard-splits one very long cue without drift" {
  let text = "字".repeat(100)
  let cues = @srtkit.split_long_cues(
    [{ start_ms: 1000, end_ms: 11000, text, }],
    10,
  )
  assert_eq(cues.length(), 10)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[cues.length() - 1].end_ms, 11000)
  for i in 1..<cues.length() {
    assert_eq(cues[i].start_ms, cues[i - 1].end_ms)
  }
}

///|
test "shift_cues far negative clamps both ends at zero" {
  let cues = @srtkit.shift_cues(
    [{ start_ms: 1000, end_ms: 2000, text: "hi", }],
    -5000,
  )
  assert_eq(cues[0].start_ms, 0)
  assert_eq(cues[0].end_ms, 0)
  let later = @srtkit.shift_cues(cues, 3600000)
  assert_eq(later[0].start_ms, 3600000)
}

///|
test "validate_cues reports overlap, empty text and inverted cues" {
  let issues = @srtkit.validate_cues([
    { start_ms: 0, end_ms: 2000, text: "one", },
    { start_ms: 1000, end_ms: 3000, text: "overlaps", },
    { start_ms: 4000, end_ms: 3500, text: "", },
  ])
  assert_eq(issues.length(), 3)
  assert_true(issues[0].contains("overlaps"))
  assert_true(issues[1].contains("end is not after start"))
  assert_true(issues[2].contains("empty text"))
}

///|
test "build_cues skips blank lines and honours minimum duration" {
  let cues = @srtkit.build_cues(["", "  ", "短", ""])
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].start_ms, 0)
  assert_eq(cues[0].end_ms, 1200)
  assert_eq(@srtkit.build_cues([]).length(), 0)
}

///|
test "parse_vtt of header-only and NOTE-only documents is empty" {
  assert_eq(@srtkit.parse_vtt("WEBVTT\n\n").length(), 0)
  assert_eq(@srtkit.parse_vtt("WEBVTT\n\nNOTE\njust a comment\n").length(), 0)
  assert_eq(@srtkit.to_vtt([]), "WEBVTT\n\n")
  assert_eq(@srtkit.to_srt([]), "")
}

///|
test "reading speed at exactly the limit is not flagged" {
  let at_limit : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 1000, text: "字".repeat(20), },
  ]
  assert_eq(@srtkit.cue_chars_per_second(at_limit[0]), 20)
  assert_eq(@srtkit.check_reading_speed(at_limit).length(), 0)
  let over : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 1000, text: "字".repeat(21), },
  ]
  assert_eq(@srtkit.check_reading_speed(over).length(), 1)
  let broken : @srtkit.Cue = {
    start_ms: 1000,
    end_ms: 1000,
    text: "字".repeat(50),
  }
  assert_eq(@srtkit.cue_chars_per_second(broken), 0)
}

///|
test "extend_fast_cues stops at the next cue and leaves slow cues alone" {
  let cues = @srtkit.extend_fast_cues([
    { start_ms: 0, end_ms: 500, text: "字".repeat(30), },
    { start_ms: 1000, end_ms: 3000, text: "慢慢来", },
  ])
  assert_eq(cues[0].end_ms, 1000)
  assert_eq(cues[1].end_ms, 3000)
  let roomy = @srtkit.extend_fast_cues([
    { start_ms: 0, end_ms: 500, text: "字".repeat(30), },
  ])
  assert_eq(roomy[0].end_ms, 1500)
}

///|
test "merge_short_cues gap boundary and overlap behaviour" {
  let merged = @srtkit.merge_short_cues([
    { start_ms: 0, end_ms: 1000, text: "然后", },
    { start_ms: 1400, end_ms: 2000, text: "我们", },
  ])
  assert_eq(merged.length(), 1)
  let apart = @srtkit.merge_short_cues([
    { start_ms: 0, end_ms: 1000, text: "然后", },
    { start_ms: 1401, end_ms: 2000, text: "我们", },
  ])
  assert_eq(apart.length(), 2)
  let overlapping = @srtkit.merge_short_cues([
    { start_ms: 0, end_ms: 2000, text: "然后", },
    { start_ms: 1000, end_ms: 3000, text: "我们", },
  ])
  assert_eq(overlapping.length(), 2)
}

///|
test "join_cue_text with empty sides returns the other side" {
  assert_eq(@srtkit.join_cue_text("", "hello"), "hello")
  assert_eq(@srtkit.join_cue_text("hello", "  "), "hello")
  assert_eq(@srtkit.join_cue_text("你好", "world"), "你好world")
  assert_eq(@srtkit.join_cue_text("hello ", " 世界"), "hello世界")
}

///|
test "normalize_cues handles full-width spaces and unterminated markup" {
  let cues = @srtkit.normalize_cues([
    { start_ms: 0, end_ms: 1000, text: "你好　　世界", },
    { start_ms: 1000, end_ms: 2000, text: "1 < 2 是对的", },
    { start_ms: 2000, end_ms: 3000, text: "<i></i>", },
  ])
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].text, "你好 世界")
  assert_eq(cues[1].text, "1 < 2 是对的")
}

///|
test "span_ms and stats of single and empty cue lists" {
  assert_eq(@srtkit.span_ms([]), 0)
  assert_eq(
    @srtkit.span_ms([{ start_ms: 500, end_ms: 2500, text: "x", }]),
    2000,
  )
  let stats = @srtkit.cue_stats([])
  assert_eq(stats.cue_count, 0)
  assert_eq(stats.avg_duration_ms, 0)
  assert_eq(stats.max_chars_per_second, 0)
}

///|
test "sort_cues is stable for equal start times" {
  let cues = @srtkit.sort_cues([
    { start_ms: 1000, end_ms: 2000, text: "first", },
    { start_ms: 0, end_ms: 500, text: "earlier", },
    { start_ms: 1000, end_ms: 3000, text: "second", },
  ])
  assert_eq(cues[0].text, "earlier")
  assert_eq(cues[1].text, "first")
  assert_eq(cues[2].text, "second")
}

///|
test "srt round-trip is idempotent" {
  let doc = "1\n00:00:01,000 --> 00:00:03,500\n你好，世界。\n\n" +
    "2\n00:00:04,000 --> 00:00:06,000\n第二句。\n\n"
  let once = @srtkit.to_srt(@srtkit.parse_srt(doc))
  let twice = @srtkit.to_srt(@srtkit.parse_srt(once))
  assert_eq(once, doc)
  assert_eq(twice, once)
}

///|
test "suggest_max_chars never returns less than one" {
  assert_eq(@srtkit.suggest_max_chars(0), 1)
  assert_eq(@srtkit.suggest_max_chars(-1000), 1)
  assert_eq(@srtkit.suggest_max_chars(10), 1)
  assert_eq(@srtkit.suggest_max_chars(2000), 40)
}
