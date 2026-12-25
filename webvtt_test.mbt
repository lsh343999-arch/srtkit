///|
test "to_vtt writes header and dot timestamps" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 1000, end_ms: 3500, text: "第一句字幕", },
    { start_ms: 4000, end_ms: 6000, text: "第二句", },
  ]
  assert_eq(
    @srtkit.to_vtt(cues),
    "WEBVTT\n\n00:00:01.000 --> 00:00:03.500\n第一句字幕\n\n" +
    "00:00:04.000 --> 00:00:06.000\n第二句\n\n",
  )
  assert_eq(@srtkit.format_timestamp_vtt(83456), "00:01:23.456")
}

///|
test "parse_vtt handles header, NOTE, identifiers and settings" {
  let doc =
    #|WEBVTT - 示例
    #|
    #|NOTE 这是注释块
    #|不应该变成字幕
    #|
    #|cue-1
    #|00:00:01.000 --> 00:00:03.500 align:start position:0%
    #|第一句字幕
    #|
    #|00:00:04.000 --> 00:00:06.000
    #|第二句
    #|
  let cues = @srtkit.parse_vtt(doc)
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].start_ms, 1000)
  assert_eq(cues[0].end_ms, 3500)
  assert_eq(cues[0].text, "第一句字幕")
  assert_eq(cues[1].text, "第二句")
}

///|
test "SRT and WebVTT round-trip through Cue" {
  let cues : Array[@srtkit.Cue] = [
    { start_ms: 500, end_ms: 2000, text: "你好，世界", },
    { start_ms: 2500, end_ms: 4000, text: "第二行\n有两行", },
  ]
  let from_vtt = @srtkit.parse_vtt(@srtkit.to_vtt(cues))
  assert_eq(from_vtt.length(), 2)
  assert_eq(from_vtt[0], cues[0])
  assert_eq(from_vtt[1], cues[1])
  // SRT input can be converted to WebVTT and back without loss.
  let from_srt = @srtkit.parse_srt(@srtkit.to_srt(cues))
  assert_eq(@srtkit.parse_vtt(@srtkit.to_vtt(from_srt))[1], cues[1])
}
