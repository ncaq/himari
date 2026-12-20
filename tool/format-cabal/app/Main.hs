-- | Gitで管理している全てのcabalファイルをcabal-gildで整形するコマンド。
module Main (main) where

import Data.Text qualified as T
import FormatCabal
import Himari
import Options.Applicative qualified as O

-- | treefmtが渡すファイルは受け取りますが使いません。
-- 渡されたファイルに関わらず全てのcabalファイルを整形するためです。
optionsParser :: O.Parser ()
optionsParser =
  void . many . O.strArgument @Text $
    O.metavar "FILE..."
      <> O.help "Ignored. treefmt passes the changed files."

parserInfo :: O.ParserInfo ()
parserInfo =
  O.info (optionsParser <**> O.helper) $
    O.fullDesc
      <> O.progDesc "Format all of the cabal files tracked by Git with cabal-gild."

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
main :: IO ()
main = do
  O.execParser parserInfo
  run `catchAny` \exception -> do
    runSimpleEnv . logErrorN . T.pack $ displayException exception
    throwM $ ExitFailure 1
