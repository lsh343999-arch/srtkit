///|
/// srtkit command-line tool: split, shift, convert, check and build
/// subtitle timelines from the terminal.
///
/// Usage examples (from the project root):
///   moon run cmd/srtkit -- split --max-chars 16 examples/sample.srt
///   moon run cmd/srtkit -- shift 500 examples/sample.srt
///   moon run cmd/srtkit -- convert --to vtt examples/sample.srt
///   moon run cmd/srtkit -- convert --to ass examples/sample.srt
///   moon run cmd/srtkit -- check examples/sample.srt
///   cat script.txt | moon run cmd/srtkit -- build
///
/// Input is read from the file argument, or from stdin when the file
/// is omitted or "-". SRT, WebVTT and ASS input are auto-detected.
/// Output goes to stdout, or to the file given with -o/--output.

///|
let version : String = "0.3.0"

///|
fn usage() -> String {
  (
    #|srtkit 0.3.0 - subtitle timeline toolkit
    #|
    #|Usage: srtkit <command> [options] [file]
    #|
    #|Commands:
    #|  split     Split cues longer than --max-chars (default 16)
    #|  shift     Shift all cues by <ms> milliseconds (may be negative)
    #|  convert   Convert between SRT, WebVTT and ASS (--to srt|vtt|ass)
    #|  merge     Merge neighbouring short cues (--max-gap, --max-chars)
    #|  normalize Strip markup and tidy whitespace
    #|  check     Validate the timeline and print statistics
    #|  stats     Print cue statistics only
    #|  build     Build a timeline from plain text lines (a script)
    #|
    #|Options:
    #|  -o, --output <file>    Write output to a file instead of stdout
    #|      --max-chars <n>    Character limit for split/merge
    #|      --max-gap <ms>     Max silence gap for merge (default 400)
    #|      --to <srt|vtt|ass> Target format for convert
    #|      --ms-per-char <n>  Reading pace for build (default 220)
    #|      --min-duration <ms> Minimum cue duration for build (default 1200)
    #|      --gap <ms>         Silence between built cues (default 120)
    #|  -h, --help             Show this help
    #|      --version          Show version
    #|
    #|Input is SRT, WebVTT or ASS (auto-detected), read from [file] or stdin.
    #|Exit codes: 0 ok, 1 check found problems, 2 usage or input error.
  )
}

///|
fn fail(message : String) -> Unit {
  eprintln("srtkit: error: " + message)
  @env.exit(2)
}

///|
fn parse_int_arg(text : String, what : String) -> Int32 {
  let mut digits = text
  let mut sign = 1
  if digits.has_prefix("-") {
    sign = -1
    digits = digits[1:].to_owned()
  } else if digits.has_prefix("+") {
    digits = digits[1:].to_owned()
  }
  if digits.length() == 0 {
    fail(what + " needs an integer, got \"" + text + "\"")
  }
  let mut value = 0
  for c in digits.iter() {
    if c < '0' || c > '9' {
      fail(what + " needs an integer, got \"" + text + "\"")
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  sign * value
}

///|
fn is_negative_number(text : String) -> Bool {
  if !text.has_prefix("-") || text.length() < 2 {
    return false
  }
  for c in text[1:].iter() {
    if c < '0' || c > '9' {
      return false
    }
  }
  true
}

///|
struct Options {
  mut command : String
  mut file : String?
  mut output : String?
  mut max_chars : Int32
  mut max_gap : Int32
  mut to_format : String
  mut shift_ms : Int32
  mut ms_per_char : Int32
  mut min_duration : Int32
  mut gap : Int32
}

///|
fn parse_args(args : Array[String]) -> Options {
  let opts : Options = {
    command: "",
    file: None,
    output: None,
    max_chars: 16,
    max_gap: 400,
    to_format: "",
    shift_ms: 0,
    ms_per_char: 220,
    min_duration: 1200,
    gap: 120,
  }
  let positional : Array[String] = []
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    let mut value = ""
    let mut needs_value = false
    match arg {
      "-o"
      | "--output"
      | "--max-chars"
      | "--max-gap"
      | "--to"
      | "--ms-per-char"
      | "--min-duration"
      | "--gap" => {
        needs_value = true
        if i + 1 >= args.length() {
          fail("option " + arg + " needs a value")
        }
        value = args[i + 1]
        i = i + 1
      }
      _ => ()
    }
    if needs_value {
      match arg {
        "-o" | "--output" => opts.output = Some(value)
        "--max-chars" => opts.max_chars = parse_int_arg(value, "--max-chars")
        "--max-gap" => opts.max_gap = parse_int_arg(value, "--max-gap")
        "--to" => opts.to_format = value
        "--ms-per-char" =>
          opts.ms_per_char = parse_int_arg(value, "--ms-per-char")
        "--min-duration" =>
          opts.min_duration = parse_int_arg(value, "--min-duration")
        "--gap" => opts.gap = parse_int_arg(value, "--gap")
        _ => ()
      }
    } else if arg == "-h" || arg == "--help" || arg == "help" {
      println(usage())
      @env.exit(0)
    } else if arg == "--version" || arg == "version" {
      println("srtkit " + version)
      @env.exit(0)
    } else if arg.has_prefix("-") &&
      arg != "-" &&
      positional.length() > 0 &&
      !is_negative_number(arg) {
      fail("unknown option \"" + arg + "\" (try --help)")
    } else {
      positional.push(arg)
    }
    i = i + 1
  }
  if positional.length() == 0 {
    eprintln(usage())
    @env.exit(2)
  }
  opts.command = positional[0]
  // shift takes its millisecond offset as the first positional argument.
  let mut rest_start = 1
  if opts.command == "shift" {
    if positional.length() < 2 {
      fail("shift needs a millisecond offset, e.g. `srtkit shift 500 in.srt`")
    }
    opts.shift_ms = parse_int_arg(positional[1], "shift offset")
    rest_start = 2
  }
  if positional.length() > rest_start + 1 {
    fail("too many arguments (try --help)")
  }
  if positional.length() == rest_start + 1 {
    opts.file = Some(positional[rest_start])
  }
  opts
}

///|
async fn read_input(opts : Options) -> String {
  match opts.file {
    None | Some("-") => @stdio.stdin.text.read_all()
    Some(path) =>
      try @fs.read_text(path) catch {
        _ => {
          fail("cannot read file \"" + path + "\"")
          ""
        }
      } noraise {
        content => content
      }
  }
}

///|
async fn write_output(opts : Options, content : String) -> Unit {
  match opts.output {
    None => @stdio.stdout.text.write(content)
    Some(path) =>
      try @fs.write_text(path, content) catch {
        _ => fail("cannot write file \"" + path + "\"")
      } noraise {
        _ => ()
      }
  }
}

///|
fn parse_input(content : String) -> Array[@lib.Cue] {
  let trimmed = content.trim()
  if trimmed.has_prefix("WEBVTT") {
    @lib.parse_vtt(content)
  } else if content.contains("[Events]") || content.contains("Dialogue:") {
    @lib.parse_ass(content)
  } else {
    @lib.parse_srt(content)
  }
}

///|
fn require_cues(cues : Array[@lib.Cue]) -> Unit {
  if cues.length() == 0 {
    fail("no subtitle cues found in input (expected SRT, WebVTT or ASS)")
  }
}

///|
async fn main {
  let argv = @env.args()
  let args : Array[String] = []
  // argv[0] is the executable; under `moon run` it may be the moon
  // binary itself, so drop everything up to the first known command
  // only when it is not already the first argument.
  for i in 1..<argv.length() {
    args.push(argv[i])
  }
  let opts = parse_args(args)
  match opts.command {
    "build"
    | "split"
    | "shift"
    | "convert"
    | "merge"
    | "normalize"
    | "check"
    | "stats" => ()
    other => {
      eprintln("srtkit: error: unknown command \"" + other + "\"")
      eprintln(usage())
      @env.exit(2)
    }
  }
  let content = read_input(opts)
  match opts.command {
    "build" => {
      let lines : Array[String] = []
      for
        line in content
        .replace_all(old="\r\n", new="\n")
        .replace_all(old="\r", new="\n")
        .split("\n") {
        lines.push(line.to_owned())
      }
      let cues = @lib.build_cues(
        lines,
        ms_per_char=opts.ms_per_char,
        min_duration_ms=opts.min_duration,
        gap_ms=opts.gap,
      )
      require_cues(cues)
      write_output(opts, @lib.to_srt(cues))
    }
    "split" | "shift" | "convert" | "merge" | "normalize" | "check" | "stats" => {
      let cues = parse_input(content)
      require_cues(cues)
      match opts.command {
        "split" => {
          if opts.max_chars <= 0 {
            fail("--max-chars must be positive")
          }
          write_output(
            opts,
            @lib.to_srt(@lib.split_long_cues(cues, opts.max_chars)),
          )
        }
        "shift" =>
          write_output(opts, @lib.to_srt(@lib.shift_cues(cues, opts.shift_ms)))
        "merge" =>
          write_output(
            opts,
            @lib.to_srt(
              @lib.merge_short_cues(
                cues,
                max_gap_ms=opts.max_gap,
                max_chars=if opts.max_chars == 16 { 24 } else { opts.max_chars },
              ),
            ),
          )
        "normalize" =>
          write_output(opts, @lib.to_srt(@lib.normalize_cues(cues)))
        "convert" =>
          match opts.to_format {
            "vtt" => write_output(opts, @lib.to_vtt(cues))
            "srt" => write_output(opts, @lib.to_srt(cues))
            "ass" => write_output(opts, @lib.to_ass(cues))
            "" => fail("convert needs --to srt, --to vtt or --to ass")
            other =>
              fail(
                "unknown target format \"" + other + "\" (use srt, vtt or ass)",
              )
          }
        "stats" => write_output(opts, @lib.stats_report(cues) + "\n")
        "check" => {
          let issues = @lib.validate_cues(cues)
          let speed = @lib.check_reading_speed(cues)
          let mut report = @lib.stats_report(cues) + "\n"
          if issues.length() == 0 && speed.length() == 0 {
            report = report + "check: ok, no problems found\n"
          } else {
            for issue in issues {
              report = report + "problem: " + issue + "\n"
            }
            for issue in speed {
              report = report + "problem: " + issue + "\n"
            }
          }
          write_output(opts, report)
          if issues.length() > 0 || speed.length() > 0 {
            @env.exit(1)
          }
        }
        _ => ()
      }
    }
    other => {
      eprintln("srtkit: error: unknown command \"" + other + "\"")
      eprintln(usage())
      @env.exit(2)
    }
  }
}
