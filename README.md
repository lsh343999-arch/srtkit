# srtkit

用 MoonBit 写的字幕时间轴工具库：解析、拆分、合并、平移、校验和生成 SRT / WebVTT / ASS 字幕。
A small MoonBit library for parsing, splitting, merging, shifting,
validating and generating SRT / WebVTT / ASS subtitles with millisecond timestamps.

**在线版**：https://lsh343999-arch.github.io/srtkit/web/ —— 浏览器
playground（逻辑为本库编译成的 JavaScript，见下方“浏览器在线版”），
粘贴字幕即可拆分、平移、互转、校验。

做短视频和口播内容时经常遇到三个问题：字幕一条太长、时间轴整体偏移、
只有文案没有时间。srtkit 把这三件事做成一组可测试的纯函数，不依赖任何
第三方包。

## 功能

| 函数 | 作用 |
| --- | --- |
| `parse_srt(content)` | 解析 SRT 文档，坏块自动跳过，不因一条坏字幕丢全文件 |
| `to_srt(cues)` | 渲染回 SRT，自动从 1 重新编号 |
| `parse_timestamp(s)` / `format_timestamp(ms)` | `HH:MM:SS,mmm` 与毫秒互转，兼容 WebVTT 的点号小数 |
| `split_text(text, max_chars)` | 按字数上限拆文本，优先在标点/空格处断句，无断点时硬拆 |
| `split_long_cues(cues, max_chars)` | 拆过长字幕，时长按字数比例分配，末条结束时间不变、不漂移 |
| `build_cues(lines, ...)` | 只有文案时按字数生成逐句时间轴（可调每字毫秒数、最短时长、间隔） |
| `shift_cues(cues, offset_ms)` | 整体平移时间轴，负数提前，结果钳制在 0 以上 |
| `sort_cues(cues)` | 按开始时间排序 |
| `validate_cues(cues)` | 检查时长倒置、空文本、乱序、重叠，返回问题清单 |
| `span_ms(cues)` / `char_count(s)` | 时间轴总跨度 / 按可见字符计数（中文、emoji 各算 1） |
| `parse_vtt(content)` / `to_vtt(cues)` | 解析/生成 WebVTT（浏览器 `<track>` 格式），处理 NOTE 块、cue 标识和设置 |
| `parse_ass(content)` / `to_ass(cues)` | 解析/生成 ASS/SSA（mpv/VLC/PotPlayer 常用格式）：按 `[Events]` 的 `Format:` 字段序解析，文本可含逗号，`{\...}` 样式标签剥离、`\N` 转换行；渲染带标准头与 Default 样式 |
| `srt_to_ass(content)` / `ass_to_srt(content)` | SRT 与 ASS 一步互转 |
| `format_timestamp_ass(ms)` / `parse_timestamp_ass(s)` | ASS 的 `H:MM:SS.cc`（厘秒）时间戳互转 |
| `cue_chars_per_second(cue)` / `check_reading_speed(cues, ...)` | 计算每条字幕的阅读速度（字/秒），报告超速字幕 |
| `suggest_max_chars(duration_ms, ...)` / `extend_fast_cues(cues, ...)` | 按时长建议字数上限 / 延长超速字幕的显示时间（不越过下一条） |
| `merge_short_cues(cues, ...)` / `join_cue_text(a, b)` | 合并相邻短句（自动字幕的碎句），中文无缝拼接、英文自动补空格 |
| `normalize_cues(cues)` / `strip_markup(text)` | 去除 `<i>` 等标记、规范化空白、删空字幕 |
| `cue_stats(cues, ...)` / `stats_report(cues, ...)` | 整文件统计：条数、平均时长、最高读速、超速条数 |

## 安装

在已有 MoonBit 模块中添加依赖（包发布在
[mooncakes.io](https://mooncakes.io)）：

```bash
moon add lsh343999-arch/srtkit
```

然后在 `moon.pkg` 的 `import` 中加入 `"lsh343999-arch/srtkit"`，
代码里以 `@srtkit` 引用（见下方示例）。

也可以从源码构建：

```bash
git clone https://github.com/lsh343999-arch/srtkit.git
cd srtkit
moon build
moon test
moon run cmd/main
```

需要 MoonBit 工具链（https://www.moonbitlang.com/download），
本项目在 moonc v1.0.0-rc3 上开发与测试。

## 快速开始

```moonbit
let cues = @srtkit.parse_srt(
  "1\n00:00:01,000 --> 00:00:09,000\n欢迎来到今天的节目，我们先聊聊 AI 编程工具能帮普通人做什么。\n",
)
// 把超过 16 字的字幕拆开，时长按字数比例分配
let split = @srtkit.split_long_cues(cues, 16)
println(@srtkit.to_srt(split))

// 只有文案、没有时间时，生成逐句时间轴
let generated = @srtkit.build_cues(["早上好，今天也要加油。", "我们明天见。"])
println(@srtkit.to_srt(generated))
```

## 命令行工具

`cmd/srtkit` 是一个可直接用的 CLI（native 后端）：从文件或 stdin
读 SRT / WebVTT / ASS（自动识别），输出到 stdout 或 `-o` 指定的文件。
退出码：0 正常、1 `check` 发现问题、2 用法或输入错误。

```bash
moon run --target native cmd/srtkit -- --help
# 或先构建再直接运行：
moon build --target native --release cmd/srtkit
```

拆长字幕（每条最多 16 字，时长按字数比例分配）：

```bash
$ srtkit split --max-chars 16 examples/sample.srt
1
00:00:01,000 --> 00:00:03,105
欢迎来到今天的节目，

2
00:00:03,105 --> 00:00:05,842
我们先聊聊最近很火的 AI

3
00:00:05,842 --> 00:00:09,000
编程工具到底能帮普通人做什么。

4
00:00:09,500 --> 00:00:12,000
答案是：先把一件小事做完。
```

整体提前半秒（负数平移，钳制在 0 以上）：

```bash
$ srtkit shift -500 examples/sample.srt
1
00:00:00,500 --> 00:00:08,500
欢迎来到今天的节目，我们先聊聊最近很火的 AI 编程工具到底能帮普通人做什么。
```

转成 ASS（mpv/VLC/PotPlayer 直接打开；`--to srt`/`--to vtt` 亦可，
ASS 输入同样自动识别，样式标签会被剥离、`\N` 转成换行）：

```bash
$ srtkit convert --to ass examples/sample.srt
[Script Info]
Title: srtkit subtitles
ScriptType: v4.00+
...
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:09.00,Default,,0,0,0,,欢迎来到今天的节目，我们先聊聊最近很火的 AI 编程工具到底能帮普通人做什么。
Dialogue: 0,0:00:09.50,0:00:12.00,Default,,0,0,0,,答案是：先把一件小事做完。

$ srtkit convert --to srt examples/sample.ass
1
00:00:01,000 --> 00:00:03,500
欢迎来到今天的节目，
我们先聊聊 AI 编程工具。
```

转成浏览器 `<track>` 用的 WebVTT：

```bash
$ srtkit convert --to vtt examples/sample.srt
WEBVTT

00:00:01.000 --> 00:00:09.000
欢迎来到今天的节目，我们先聊聊最近很火的 AI 编程工具到底能帮普通人做什么。
```

发布前体检（校验 + 统计，有问题时退出码为 1）：

```bash
$ srtkit check examples/sample.srt
cues: 2
total chars: 52
avg duration: 5250 ms
max reading speed: 5 chars/sec
cues over 20 chars/sec: 0
span: 11000 ms
check: ok, no problems found
```

只有文案、没有时间时，从 stdin 生成时间轴：

```bash
$ printf '早上好，今天也要加油。\n我们明天见。\n' | srtkit build
1
00:00:00,000 --> 00:00:02,420
早上好，今天也要加油。

2
00:00:02,540 --> 00:00:03,860
我们明天见。
```

另外还有 `merge`（合并碎句）、`normalize`（去标记、整空白）、
`stats`（只出统计）子命令，`srtkit --help` 有完整说明。

## 运行演示与测试

需要先安装 MoonBit 工具链（https://www.moonbitlang.com/download）。

```bash
moon test          # 54 个黑盒测试（含边界与 ASS 测试）
moon run cmd/main  # 可运行演示：解析 → 拆长句 → 校验 → 生成 → WebVTT → 合并/规范化 → 读速与统计
```

演示的实际输出见 `examples/demo-output.txt`，示例字幕见 `examples/sample.srt`。

## 浏览器在线版

`web/index.html` + `web/srtkit.js` 是一个零依赖的单页 playground：
粘贴 SRT / WebVTT / ASS（或纯文案），选择拆分、平移、互转
（SRT/WebVTT/ASS）、合并、规范化、校验统计、文案生成时间轴，
右侧实时出结果并可一键复制。全部逻辑在浏览器本地运行，不上传内容。

`srtkit.js` 不是手写的 JS 复刻，而是 `cmd/web`（调用本库的
`process` 函数）经 `moon build --target js --release` 编译的产物，
由 `scripts/build-web.sh` 生成并导出为 `globalThis.srtkitProcess`。
重新生成：

```bash
bash scripts/build-web.sh
```

在线使用：https://lsh343999-arch.github.io/srtkit/web/
（GitHub Pages 托管，无需安装）。

本地打开（备选）：直接用浏览器打开 `web/index.html`，或在仓库根目录
`python3 -m http.server 8000` 后访问 `http://localhost:8000/web/`。

## 设计取舍

- **时间一律用整数毫秒**，不用浮点秒，避免累加误差导致时间轴漂移。
- **解析容错、校验显式**：`parse_srt` 跳过坏块保证可用性，问题清单交给
  `validate_cues` 明确报告，不静默吞掉错误。
- **拆分不漂移**：拆长句时各段时长按字数比例分配，最后一段的结束时间
  与原字幕严格一致，后续字幕不受影响。
- **零依赖**：只用 MoonBit 标准库，方便在 Wasm / JS / Native 各后端复用。

## 已知限制

- SRT / WebVTT 只处理核心格式（时间行、文本）；ASS 解析保留时间与文本，
  样式、位置、特效按设计丢弃（`{\...}` 标签剥离），渲染时生成统一的
  Default 样式。ASS 时间戳只有厘秒精度，渲染会截断最后一位毫秒。
- `build_cues` 的时长是按字数估算的，适合做初版时间轴，不替代语音对齐。
- 拆句按标点和字数规则进行，不做语义分词。

## 许可证

MIT，见 `LICENSE`。本项目为原创实现，未移植或复制其他字幕库代码；
开发过程中使用了 AI 编程工具辅助，代码与测试均经工具链实际运行验证。
