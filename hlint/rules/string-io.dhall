-- String IO警告
let Types = ../Types.dhall

let Builder = ../Builder.dhall

let -- 標準入出力のエンコーディングがロケールに従うことは問題にしません。
    -- 端末のエンコーディングはロケールが宣言するもので、
    -- 合わない文字は文字化けさせるより例外にして、ロケールの設定を直してもらう方がよいからです。
    -- `Text`の標準入出力もロケールに従うので、禁止の理由は`String`であることです。
    -- ファイルの中身のエンコーディングはロケールと関係が無いので、
    -- ファイルを読み書きする関数には常にUTF-8で読み書きする`Data.Text.IO.Utf8`を案内します。
    stringIOMessage =
      "String IO. Use Text or ByteString."

let getChar =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "getChar"
        stringIOMessage

let getLine =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "getLine"
        stringIOMessage

let getContentsMessage = "Lazy String IO. Use strict Text or ByteString."

let getContents =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "getContents"
        getContentsMessage

let readFileMessage =
          "Lazy IO + locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.readFile or Data.ByteString.readFile."

let readFile =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "readFile"
        readFileMessage

let interactMessage = "Lazy String IO. Use strict Text or ByteString."

let interact =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "interact"
        interactMessage

let readIOMessage = "String IO + partial (uses read)."

let readIO =
      Builder.restrictReexportedBySafePrelude "System.IO" "readIO" readIOMessage

let readLnMessage = "String IO + partial (uses read)."

let readLn =
      Builder.restrictReexportedBySafePrelude "System.IO" "readLn" readLnMessage

let putChar =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "putChar"
        stringIOMessage

let putStr =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "putStr"
        stringIOMessage

let putStrLn =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "putStrLn"
        stringIOMessage

let print =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "print"
        stringIOMessage

let writeFileMessage =
          "Locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.writeFile or Data.ByteString.writeFile."

let writeFile =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "writeFile"
        writeFileMessage

let appendFileMessage =
          "Locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.appendFile or Data.ByteString.appendFile."

let appendFile =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "appendFile"
        appendFileMessage

let dieMessage = "Writes String to stderr. Log with Text and use exitFailure."

let die = Builder.restrictReexportedBySafePrelude "System.Exit" "die" dieMessage

let rules
    : List Types.Rule
    = [ Builder.functions
          (   getChar
            # getLine
            # getContents
            # readFile
            # interact
            # readIO
            # readLn
            # putChar
            # putStr
            # putStrLn
            # print
            # writeFile
            # appendFile
            # die
          )
      ]

in  rules
