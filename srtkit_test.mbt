///|
test "parse_timestamp accepts SRT and WebVTT style fractions" {
  assert_eq(@srtkit.parse_timestamp("00:01:23,456"), Some(83456))
  assert_eq(@srtkit.parse_timestamp("01:00:00.000"), Some(3600000))
  assert_eq(@srtkit.parse_timestamp("00:00:01,5"), Some(1500))
  assert_eq(@srtkit.parse_timestamp("00:00:01,45"), Some(1450))
  assert_eq(@srtkit.parse_timestamp(" 00:00:02,000 "), Some(2000))
}

///|
test "parse_timestamp rejects malformed input" {
  assert_eq(@srtkit.parse_timestamp(""), None)
  assert_eq(@srtkit.parse_timestamp("not a time"), None)
  assert_eq(@srtkit.parse_timestamp("00:61:00,000"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:61,000"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:01"), None)
  assert_eq(@srtkit.parse_timestamp("00:00:01,0000"), None)
}

///|
test "format_timestamp round-trips and clamps negatives" {
  assert_eq(@srtkit.format_timestamp(83456), "00:01:23,456")
  assert_eq(@srtkit.format_timestamp(3600000), "01:00:00,000")
  assert_eq(@srtkit.format_timestamp(0), "00:00:00,000")
  assert_eq(@srtkit.format_timestamp(-500), "00:00:00,000")
  assert_eq(
    @srtkit.parse_timestamp(@srtkit.format_timestamp(3723045)),
    Some(3723045),
  )
}

///|
test "char_count counts visible characters" {
  assert_eq(@srtkit.char_count("hello"), 5)
  assert_eq(@srtkit.char_count("你好世界"), 4)
  assert_eq(@srtkit.char_count(""), 0)
}

///|
test "parse_srt parses blocks and skips broken ones" {
  let doc =
    #|1
    #|00:00:01,000 --> 00:00:03,500
    #|第一句字幕
    #|
    #|2
    #|broken timing line
    #|这一块会被跳过
    #|
    #|3
    #|00:00:04,000 --> 00:00:06,000
    #|第二句
    #|有两行
    #|
  let cues = @srtkit.parse_srt(doc)
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 3500)
  assert_eq(cues[0].text, "第一句字幕")
  assert_eq(cues[1].text, "第二句\n有两行")
}

///|
test "parse_srt handles CRLF and to_srt renumbers" {
  let doc = "7\r\n00:00:01,000 --> 00:00:02,000\r\n你好\r\n\r\n"
  let cues = @srtkit.parse_srt(doc)
  assert_eq(cues.length(), 1)
  assert_eq(
    @srtkit.to_srt(cues),
    "1\n00:00:01,000 --> 00:00:02,000\n你好\n\n",
  )
}

///|
test "split_text prefers punctuation breaks and respects the limit" {
  let chunks = @srtkit.split_text(
    "今天天气很好，我们一起去公园散步吧。记得带水！", 10,
  )
  assert_eq(chunks.length() >= 2, true)
  for chunk in chunks {
    assert_eq(@srtkit.char_count(chunk) <= 10, true)
  }
  assert_eq(chunks[0], "今天天气很好，")
}

///|
test "split_text hard-splits a run with no break point" {
  let chunks = @srtkit.split_text("aaaaaaaaaaaaaaaaaaaa", 8)
  assert_eq(chunks.length(), 3)
  assert_eq(chunks[0], "aaaaaaaa")
  assert_eq(chunks[2], "aaaa")
}

///|
test "split_long_cues shares time proportionally without drift" {
  let cues : Array[@srtkit.Cue] = [
    {
      start_ms: 0,
      end_ms: 10000,
      text: "第一部分内容比较长一些，第二部分短。",
    },
  ]
  let split = @srtkit.split_long_cues(cues, 10)
  assert_eq(split.length(), 2)
  assert_eq(split[0].start_ms, 0)
  assert_eq(split[1].end_ms, 10000)
  assert_eq(split[0].end_ms, split[1].start_ms)
  // First chunk has more characters, so it gets more than half the time.
  assert_eq(split[0].end_ms > 5000, true)
}

///|
test "build_cues lays out lines with duration by length" {
  let cues = @srtkit.build_cues(
    ["短句", "这是一句明显更长的字幕文本内容"],
    start_ms=1000,
    ms_per_char=200,
    min_duration_ms=1000,
    gap_ms=100,
  )
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 2000)
  assert_eq(cues[1].start_ms, 2100)
  assert_eq(cues[1].end_ms > cues[1].start_ms + 1000, true)
}

///|
test "shift_cues clamps at zero" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 500, end_ms: 1500, text: "a", },
    { start_ms: 2000, end_ms: 3000, text: "b", },
  ]
  let shifted = @srtkit.shift_cues(cues, -1000)
  assert_eq(shifted[0].start_ms, 0)
  assert_eq(shifted[0].end_ms, 500)
  assert_eq(shifted[1].start_ms, 1000)
}

///|
test "sort_cues and validate_cues catch timeline problems" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 3000, end_ms: 2000, text: "倒置", },
    { start_ms: 1000, end_ms: 4000, text: "重叠", },
  ]
  let sorted = @srtkit.sort_cues(cues)
  assert_eq(sorted[0].start_ms, 1000)
  let issues = @srtkit.validate_cues(cues)
  assert_eq(issues.length() >= 2, true)
  assert_eq(@srtkit.validate_cues(sorted).length() >= 1, true)
  let clean : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 1000, text: "好", },
    { start_ms: 1000, end_ms: 2000, text: "的", },
  ]
  assert_eq(@srtkit.validate_cues(clean).length(), 0)
  assert_eq(@srtkit.span_ms(clean), 2000)
  assert_eq(@srtkit.span_ms([]), 0)
}
