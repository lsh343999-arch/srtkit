///|
test "strip_markup removes tags but keeps literal angle brackets" {
  assert_eq(@srtkit.strip_markup("<i>斜体字幕</i>"), "斜体字幕")
  assert_eq(
    @srtkit.strip_markup("<font color=\"#ffffff\">带颜色</font>"),
    "带颜色",
  )
  assert_eq(@srtkit.strip_markup("1 < 2 是对的"), "1 < 2 是对的")
  assert_eq(
    @srtkit.strip_markup("没有闭合的 <标记"),
    "没有闭合的 <标记",
  )
}

///|
test "normalize_cues cleans whitespace and drops empty cues" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 0, end_ms: 1000, text: "  你好   世界  ", },
    { start_ms: 1000, end_ms: 2000, text: "   ", },
    {
      start_ms: 2000,
      end_ms: 3000,
      text: "<i>第一行</i>\n\n  第二行\t ",
    },
    { start_ms: 3000, end_ms: 4000, text: "全角　空格　在这里", },
  ]
  let cleaned = @srtkit.normalize_cues(cues)
  assert_eq(cleaned.length(), 3)
  assert_eq(cleaned[0].text, "你好 世界")
  assert_eq(cleaned[0].start_ms, 0)
  assert_eq(cleaned[1].text, "第一行\n第二行")
  assert_eq(cleaned[1].start_ms, 2000)
  assert_eq(cleaned[2].text, "全角 空格 在这里")
}
