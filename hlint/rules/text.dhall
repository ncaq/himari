let Prelude = ../Prelude.dhall

let Types = ../Types.dhall

let Builder = ../Builder.dhall

let partialTextCommon =
      \(module : Text) ->
        [ Builder.restrictInModule module "head" "Use ${module}.uncons instead"
        , Builder.restrictInModule module "tail" "Use ${module}.uncons instead"
        , Builder.restrictInModule module "init" "Use ${module}.unsnoc instead"
        , Builder.restrictInModule module "last" "Use ${module}.unsnoc instead"
        , Builder.restrictInModule
            module
            "foldl1"
            "Partial: throws on empty Text. Use foldl with explicit initial value."
        , Builder.restrictInModule
            module
            "foldl1'"
            "Partial: throws on empty Text. Use foldl' with explicit initial value."
        , Builder.restrictInModule
            module
            "foldr1"
            "Partial: throws on empty Text. Use foldr with explicit initial value."
        , Builder.restrictInModule
            module
            "maximum"
            "Partial: throws on empty Text. Use fold with explicit initial value."
        , Builder.restrictInModule
            module
            "minimum"
            "Partial: throws on empty Text. Use fold with explicit initial value."
        , Builder.restrictInModule
            module
            "index"
            "Partial: throws on out-of-bounds. Use safe indexing alternatives."
        ]

let partialTextLazy =
      \(module : Text) ->
          partialTextCommon module
        # [ Builder.restrictInModule
              module
              "cycle"
              "Partial: throws on empty Text."
          ]

let unsafeTextFunctions =
      let module = "Data.Text.Unsafe"

      in  [ Builder.restrictInModule
              module
              "unsafeHead"
              "Unsafe: no bounds check. Use Data.Text.uncons instead"
          , Builder.restrictInModule
              module
              "unsafeTail"
              "Unsafe: no bounds check. Use Data.Text.uncons instead"
          , Builder.restrictInModule
              module
              "takeWord8"
              "Unsafe: no bounds check. Use Data.Text.take instead"
          , Builder.restrictInModule
              module
              "dropWord8"
              "Unsafe: no bounds check. Use Data.Text.drop instead"
          ]

let restrictFunctionsInModule =
      \(module : Text) ->
      \(message : Text -> Text) ->
        Prelude.List.map
          Text
          Types.Function
          ( \(func : Text) ->
              Builder.restrictInModule module func (message func)
          )

let -- `Data.Text.IO.Utf8`に同じ名前と型の関数がある関数です。
    localeTextIOFunctions =
      restrictFunctionsInModule
        "Data.Text.IO"
        ( \(func : Text) ->
            "Encoding depends on LANG env. Use Data.Text.IO.Utf8.${func} instead."
        )
        [ "readFile"
        , "writeFile"
        , "appendFile"
        , "hGetContents"
        , "hGetLine"
        , "hPutStr"
        , "hPutStrLn"
        , "interact"
        , "getContents"
        , "getLine"
        , "putStr"
        , "putStrLn"
        ]

let -- `Data.Text.IO.Utf8`に無いので、
    -- バイト列を読んで少しずつUTF-8として復号する方法を案内します。
    localeTextIOChunk =
      Builder.restrictInModule
        "Data.Text.IO"
        "hGetChunk"
        (     "Encoding depends on LANG env. "
          ++  "Use Data.ByteString.hGetSome "
          ++  "and Data.Text.Encoding.streamDecodeUtf8With instead."
        )

let -- 遅延IOでもある入力の関数です。
    -- UTF-8版のモジュールは`Data.Text.Lazy.IO`には無いので、
    -- 正格な`Data.Text.IO.Utf8`で読むことを案内します。
    localeLazyTextIOLazyInput =
      restrictFunctionsInModule
        "Data.Text.Lazy.IO"
        ( \(func : Text) ->
                "Lazy IO + env-dependent encoding. "
            ++  "Use Data.Text.IO.Utf8.${func} with strict Text instead."
        )
        [ "readFile", "hGetContents", "getContents", "interact" ]

let localeLazyTextIOLineInput =
      restrictFunctionsInModule
        "Data.Text.Lazy.IO"
        ( \(func : Text) ->
                "Encoding depends on LANG env. "
            ++  "Use Data.Text.IO.Utf8.${func} with strict Text instead."
        )
        [ "hGetLine", "getLine" ]

let -- 出力は正格な`Text`に変換せずに済むように、
    -- 遅延`ByteString`にUTF-8で符号化して書き出すことを案内します。
    lazyTextIOOutputMessage =
      \(byteStringModule : Text) ->
      \(func : Text) ->
            "Encoding depends on LANG env. Use ${byteStringModule}.${func} "
        ++  "with Data.Text.Lazy.Encoding.encodeUtf8 instead."

let localeLazyTextIOOutput =
      restrictFunctionsInModule
        "Data.Text.Lazy.IO"
        (lazyTextIOOutputMessage "Data.ByteString.Lazy")
        [ "writeFile", "appendFile", "hPutStr", "putStr" ]

let -- `Data.ByteString.Lazy`には改行を付けて書き出す関数が無いので、
    -- `Data.ByteString.Lazy.Char8`の関数を案内します。
    localeLazyTextIOOutputLine =
      restrictFunctionsInModule
        "Data.Text.Lazy.IO"
        (lazyTextIOOutputMessage "Data.ByteString.Lazy.Char8")
        [ "hPutStrLn", "putStrLn" ]

let rules
    : List Types.Rule
    = [ Builder.functions (partialTextCommon "Data.Text")
      , Builder.functions (partialTextLazy "Data.Text.Lazy")
      , Builder.functions unsafeTextFunctions
      , Builder.functions (localeTextIOFunctions # [ localeTextIOChunk ])
      , Builder.functions
          (   localeLazyTextIOLazyInput
            # localeLazyTextIOLineInput
            # localeLazyTextIOOutput
            # localeLazyTextIOOutputLine
          )
      ]

in  rules
