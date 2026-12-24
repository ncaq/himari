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

let -- himariは`readFile`や`putStrLn`などを`Prelude`から隠して、
    -- 同じ名前の`Text`の関数を代わりに再エクスポートしています。
    -- ファイルを読み書きする関数は`Data.Text.IO.Utf8`の、
    -- 標準入出力の関数は`Data.Text.IO`のものです。
    -- それらの関数に`Himari`などのモジュール名で修飾したルールを生成すると、
    -- 推奨している`Text`の関数にも警告が出てしまうので、
    -- 定義元の`System.IO`で修飾したルールだけを生成します。
    restrictReplacedByText
    : Text -> Text -> List Types.Function
    = \(func : Text) ->
      \(message : Text) ->
        [ Builder.restrictInModule "System.IO" func message ]

let getChar =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "getChar"
        stringIOMessage

let getLine = restrictReplacedByText "getLine" stringIOMessage

let getContentsMessage = "Lazy String IO. Use strict Text or ByteString."

let getContents = restrictReplacedByText "getContents" getContentsMessage

let readFileMessage =
          "Lazy IO + locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.readFile or Data.ByteString.readFile."

let readFile = restrictReplacedByText "readFile" readFileMessage

let interactMessage = "Lazy String IO. Use strict Text or ByteString."

let interact = restrictReplacedByText "interact" interactMessage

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

let putStr = restrictReplacedByText "putStr" stringIOMessage

let putStrLn = restrictReplacedByText "putStrLn" stringIOMessage

let print =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "print"
        stringIOMessage

let writeFileMessage =
          "Locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.writeFile or Data.ByteString.writeFile."

let writeFile = restrictReplacedByText "writeFile" writeFileMessage

let appendFileMessage =
          "Locale-dependent encoding. "
      ++  "Use Data.Text.IO.Utf8.appendFile or Data.ByteString.appendFile."

let appendFile = restrictReplacedByText "appendFile" appendFileMessage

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
