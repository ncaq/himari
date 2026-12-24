-- String IO警告
let Types = ../Types.dhall

let Builder = ../Builder.dhall

let -- 標準入出力のエンコーディングがロケールに従うことは問題にしません。
    -- 端末のエンコーディングはロケールが宣言するもので、
    -- 合わない文字は文字化けさせるより例外にして、ロケールの設定を直してもらう方がよいからです。
    -- `Text`の標準入出力もロケールに従うので、禁止の理由は`String`であることです。
    stringIOMessage =
      "String IO. Use Text or ByteString."

let -- himariは`readFile`や`putStrLn`などを`Prelude`から隠して、
    -- 同じ名前の`Text`の関数を代わりに再エクスポートしています。
    -- ファイルを読み書きする関数は`Data.Text.IO.Utf8`の、
    -- 標準入出力の関数は`Data.Text.IO`のものです。
    -- それらの関数に`Himari`などのモジュール名で修飾したルールを生成すると、
    -- 推奨している`Text`の関数にも警告が出てしまうので、
    -- 定義元の`System.IO`で修飾したルールだけを生成します。
    -- 警告文では、`import Himari`のまま同じ名前の関数を使えることを案内します。
    -- 定義元のモジュールを個別にimportされないようにするためです。
    -- 定義元のモジュールは、エンコーディングの扱いが分かるように括弧で添えます。
    -- ファイルの中身のエンコーディングはロケールと関係が無いので、
    -- ファイルを読み書きする関数は常にUTF-8で読み書きする`Data.Text.IO.Utf8`のものです。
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

let getLineMessage =
      "String IO. Use getLine of Himari (Data.Text.IO) or ByteString."

let getLine = restrictReplacedByText "getLine" getLineMessage

let getContentsMessage =
          "Lazy String IO. "
      ++  "Use getContents of Himari (strict Data.Text.IO) or ByteString."

let getContents = restrictReplacedByText "getContents" getContentsMessage

let readFileMessage =
          "Lazy IO + locale-dependent encoding. "
      ++  "Use readFile of Himari (Data.Text.IO.Utf8) or Data.ByteString.readFile."

let readFile = restrictReplacedByText "readFile" readFileMessage

let interactMessage =
          "Lazy String IO. "
      ++  "Use interact of Himari (strict Data.Text.IO) or ByteString."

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

let putStrMessage =
      "String IO. Use putStr of Himari (Data.Text.IO) or ByteString."

let putStr = restrictReplacedByText "putStr" putStrMessage

let putStrLnMessage =
      "String IO. Use putStrLn of Himari (Data.Text.IO) or ByteString."

let putStrLn = restrictReplacedByText "putStrLn" putStrLnMessage

let print =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "print"
        stringIOMessage

let writeFileMessage =
          "Locale-dependent encoding. "
      ++  "Use writeFile of Himari (Data.Text.IO.Utf8) or Data.ByteString.writeFile."

let writeFile = restrictReplacedByText "writeFile" writeFileMessage

let appendFileMessage =
          "Locale-dependent encoding. "
      ++  "Use appendFile of Himari (Data.Text.IO.Utf8) or Data.ByteString.appendFile."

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
