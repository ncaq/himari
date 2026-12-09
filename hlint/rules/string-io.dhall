-- String IO警告
let Types = ../Types.dhall

let Builder = ../Builder.dhall

let -- himariは`Data.Text.IO.Utf8`の同名の関数を`Prelude`のものの代わりに再エクスポートしています。
    -- `Himari`などのモジュール名で修飾したルールを生成すると、
    -- 推奨しているUTF-8のText版の関数にも警告が出てしまうので、
    -- 定義元の`System.IO`で修飾したルールだけを生成します。
    restrictReplacedByUtf8
    : Text -> Text -> List Types.Function
    = \(func : Text) ->
      \(message : Text) ->
        [ Builder.restrictInModule "System.IO" func message ]

let dependLangMessage = "Encoding depends on LANG env. Use Text or ByteString."

let getChar =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "getChar"
        dependLangMessage

let getLine = restrictReplacedByUtf8 "getLine" dependLangMessage

let getContentsMessage =
      "Lazy IO + env-dependent encoding. Use strict Text or ByteString."

let getContents = restrictReplacedByUtf8 "getContents" getContentsMessage

let readFileMessage =
      "Lazy IO + env-dependent encoding. Use Data.Text.IO.readFile or Data.ByteString.readFile."

let readFile = restrictReplacedByUtf8 "readFile" readFileMessage

let interactMessage = "Lazy IO + env-dependent encoding."

let interact = restrictReplacedByUtf8 "interact" interactMessage

let readIOMessage = "Env-dependent + partial (uses read)."

let readIO =
      Builder.restrictReexportedBySafePrelude "System.IO" "readIO" readIOMessage

let readLnMessage = "Env-dependent + partial (uses read)."

let readLn =
      Builder.restrictReexportedBySafePrelude "System.IO" "readLn" readLnMessage

let putChar =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "putChar"
        dependLangMessage

let putStr = restrictReplacedByUtf8 "putStr" dependLangMessage

let putStrLn = restrictReplacedByUtf8 "putStrLn" dependLangMessage

let print =
      Builder.restrictReexportedBySafePrelude
        "System.IO"
        "print"
        dependLangMessage

let writeFileMessage =
      "Env-dependent encoding. Use Data.Text.IO.writeFile or Data.ByteString.writeFile."

let writeFile = restrictReplacedByUtf8 "writeFile" writeFileMessage

let appendFileMessage =
      "Env-dependent encoding. Use Data.Text.IO.appendFile or Data.ByteString.appendFile."

let appendFile = restrictReplacedByUtf8 "appendFile" appendFileMessage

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
          )
      ]

in  rules
