-- | 利用側の手元にある設定ファイルのコピーをhimariのもので上書きするコマンド。
module Main (main) where

import Data.Text qualified as T
import Himari
import Options.Applicative qualified as O
import UpdateConfig

optionsParser :: O.Parser Options
optionsParser = do
  sourceDir <-
    O.strOption $
      O.long "source-dir"
        <> O.metavar "DIR"
        <> O.help
          ( "Directory that contains the config files of himari."
              <> " The flake of himari passes it."
          )
  names <-
    many . O.strArgument $
      O.metavar "FILE..."
        <> O.help "Names of the config files to update. All of them by default."
  pure Options{..}

parserInfo :: O.ParserInfo Options
parserInfo =
  O.info (optionsParser <**> O.helper) $
    O.fullDesc
      <> O.progDesc
        ( "Overwrite the config files at the root of the Git repository with those of himari."
            <> " Without FILE, all of the config files are updated."
        )

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
main :: IO ()
main = do
  options <- O.execParser parserInfo
  run options `catchAny` \exception -> do
    runSimpleEnv . logErrorN . T.pack $ displayException exception
    throwM $ ExitFailure 1
