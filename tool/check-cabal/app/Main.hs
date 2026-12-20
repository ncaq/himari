-- | パッケージごとに`cabal check`を実行するコマンド。
module Main (main) where

import CheckCabal
import Data.Text qualified as T
import Himari
import Options.Applicative qualified as O

optionsParser :: O.Parser [FilePath]
optionsParser =
  many . O.strArgument $
    O.metavar "FILE..."
      <> O.help "Cabal files of the packages to check. The current directory by default."

parserInfo :: O.ParserInfo [FilePath]
parserInfo =
  O.info (optionsParser <**> O.helper) $
    O.fullDesc
      <> O.progDesc "Run cabal check in the directory of each cabal file."

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
main :: IO ()
main = do
  files <- O.execParser parserInfo
  run files `catchAny` \exception -> do
    runSimpleEnv . logErrorN . T.pack $ displayException exception
    throwM $ ExitFailure 1
