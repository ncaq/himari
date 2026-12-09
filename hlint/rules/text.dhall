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

let -- `show`した`String`を`pack`する代わりに、
    -- text 2.1.2で追加された`show`を使うように提案します。
    -- `show`は`pack . show`と同じ関数なので実行時の利得はありませんが、
    -- 一度`String`を経由することを書かずに済みます。
    -- lhsとrhsは完全修飾名で書きます。
    -- hlintはlhsの修飾を利用側のimportの別名と照らし合わせるので、
    -- `T.pack (show x)`のように別名で書いたlhsはどのコードにも一致しません。
    -- 提案のrhsは利用側のimportの別名に合わせて`T.show x`のように表示されます。
    -- hlintは型を見ないので、
    -- 結果が`Text`とは限らない`convert (show x)`は対象にしません。
    preferShow =
      \(module : Text) ->
        Builder.namedHint
          "Use ${module}.show"
          "${module}.pack (show x)"
          "${module}.show x"
          (Some "${module}.show is the same as ${module}.pack . show")

let rules
    : List Types.Rule
    = [ Builder.functions (partialTextCommon "Data.Text")
      , Builder.functions (partialTextLazy "Data.Text.Lazy")
      , Builder.functions unsafeTextFunctions
      , preferShow "Data.Text"
      , preferShow "Data.Text.Lazy"
      ]

in  rules
