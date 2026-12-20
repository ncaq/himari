-- | 利用側の手元にある設定ファイルのコピーが、himariのものと一致することを検査するコマンド。
module Main (main) where

import CheckConfig
import Data.List qualified as L
import Data.Text qualified as T
import Himari
import Options.Applicative qualified as O

-- | `NAME=PATH`の形の引数を、設定ファイルの名前と手元のコピーのパスの組にします。
-- パスに`=`が含まれても読めるように、最初の`=`で分けます。
copyReader :: O.ReadM (FilePath, FilePath)
copyReader = O.eitherReader \argument ->
  case L.break (== '=') argument of
    (name@(_ : _), _ : path@(_ : _)) -> Right (name, path)
    _ -> Left $ "Expected NAME=PATH: " <> argument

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
  copies <-
    some . O.argument copyReader $
      O.metavar "NAME=PATH..."
        <> O.help "Name of a config file and the path of its copy to verify."
  pure Options{..}

parserInfo :: O.ParserInfo Options
parserInfo =
  O.info (optionsParser <**> O.helper) $
    O.fullDesc
      <> O.progDesc "Verify that the copies of the config files are equal to those of himari."

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
main :: IO ()
main = do
  options <- O.execParser parserInfo
  run options `catchAny` \exception -> do
    runSimpleEnv . logErrorN . T.pack $ displayException exception
    throwM $ ExitFailure 1
