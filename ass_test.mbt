///|
test "ASS timestamp format and parse use centiseconds" {
  assert_eq(@srtkit.format_timestamp_ass(83456), "0:01:23.45")
  assert_eq(@srtkit.format_timestamp_ass(0), "0:00:00.00")
  assert_eq(@srtkit.format_timestamp_ass(-500), "0:00:00.00")
  assert_eq(@srtkit.format_timestamp_ass(3723004), "1:02:03.00")
  assert_eq(@srtkit.parse_timestamp_ass("0:01:23.45"), Some(83450))
  assert_eq(@srtkit.parse_timestamp_ass("1:02:03.00"), Some(3723000))
  assert_eq(@srtkit.parse_timestamp_ass("not a time"), None)
  assert_eq(@srtkit.parse_timestamp_ass("0:99:00.00"), None)
}

///|
test "parse_ass reads dialogue lines and keeps commas in text" {
  let doc =
    #|[Script Info]
    #|Title: test
    #|
    #|[Events]
    #|Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
    #|Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,你好，世界, hello
    #|Dialogue: 0,0:00:03.00,0:00:04.00,Default,,0,0,0,,第二句
    #|
  let cues = @srtkit.parse_ass(doc)
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 2500)
  assert_eq(cues[0].text, "你好，世界, hello")
  assert_eq(cues[1].text, "第二句")
}

///|
test "parse_ass strips override tags but keeps literal braces" {
  let doc =
    #|[Events]
    #|Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
    #|Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,{\pos(100,200)\fad(200,200)}你好{注}
    #|
  let cues = @srtkit.parse_ass(doc)
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].text, "你好{注}")
  assert_eq(@srtkit.strip_ass_tags("{\\b1}粗体{\\b0}"), "粗体")
  assert_eq(
    @srtkit.strip_ass_tags("{\\pos(1,2)未闭合"),
    "{\\pos(1,2)未闭合",
  )
}

///|
test "parse_ass turns \\N into newline and \\h into space" {
  let doc =
    #|[Events]
    #|Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
    #|Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,第一行\N第二行\h带空格
    #|
  let cues = @srtkit.parse_ass(doc)
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].text, "第一行\n第二行 带空格")
}

///|
test "parse_ass honours a custom Format field order" {
  let doc =
    #|[Events]
    #|Format: Start, End, Text
    #|Dialogue: 0:00:01.50,0:00:02.50,只有三个字段, 带逗号
    #|
  let cues = @srtkit.parse_ass(doc)
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].start_ms, 1500)
  assert_eq(cues[0].text, "只有三个字段, 带逗号")
}

///|
test "parse_ass skips comments, bad lines and other sections" {
  let doc =
    #|[Script Info]
    #|Dialogue: 0,0:00:09.00,0:00:10.00,Default,,0,0,0,,不在 Events 里
    #|
    #|[Events]
    #|Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
    #|Comment: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,注释不是字幕
    #|Dialogue: 0,坏时间,0:00:02.00,Default,,0,0,0,,坏行跳过
    #|Dialogue: 字段不够
    #|Dialogue: 0,0:00:03.00,0:00:04.00,Default,,0,0,0,,
    #|Dialogue: 0,0:00:05.00,0:00:06.00,Default,,0,0,0,,活下来的一条
    #|
  let cues = @srtkit.parse_ass(doc)
  assert_eq(cues.length(), 1)
  assert_eq(cues[0].text, "活下来的一条")
  assert_eq(@srtkit.parse_ass("").length(), 0)
  assert_eq(@srtkit.parse_ass("完全不是字幕").length(), 0)
}

///|
test "to_ass writes a standard header and dialogue lines" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 1000, end_ms: 2500, text: "你好", },
    { start_ms: 3000, end_ms: 4500, text: "两行\n字幕", },
  ]
  let doc = @srtkit.to_ass(cues)
  assert_true(doc.contains("[Script Info]"))
  assert_true(doc.contains("ScriptType: v4.00+"))
  assert_true(doc.contains("[V4+ Styles]"))
  assert_true(doc.contains("Style: Default,"))
  assert_true(doc.contains("[Events]"))
  assert_true(
    doc.contains("Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,你好"),
  )
  assert_true(doc.contains("两行\\N字幕"))
}

///|
test "ASS round-trips through Cue, braces included" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 500, end_ms: 2000, text: "你好，世界, hello", },
    { start_ms: 2500, end_ms: 4000, text: "带{花括号}\n和换行", },
  ]
  let back = @srtkit.parse_ass(@srtkit.to_ass(cues))
  assert_eq(back.length(), 2)
  assert_eq(back[0], cues[0])
  assert_eq(back[1], cues[1])
}

///|
test "SRT and ASS convert into each other" {
  let srt = "1\n00:00:01,000 --> 00:00:02,500\n你好，世界\n\n" +
    "2\n00:00:03,000 --> 00:00:04,000\n第二句\n\n"
  let ass = @srtkit.srt_to_ass(srt)
  assert_true(ass.contains("Dialogue: 0,0:00:01.00,0:00:02.50"))
  assert_eq(@srtkit.ass_to_srt(ass), srt)
  // And the other direction: ASS input becomes numbered SRT.
  let back = @srtkit.ass_to_srt(
    "[Events]\n" +
    "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n" +
    "Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,{\\b1}你好\n",
  )
  assert_eq(back, "1\n00:00:01,000 --> 00:00:02,500\n你好\n\n")
}
