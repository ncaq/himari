-- | Gitで管理している全てのcabalファイルをcabal-gildで整形するコマンド。
module Main (main) where

import Control.Monad (void)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.IO.Utf8 qualified as TO
import FormatCabal
import Options.Applicative qualified as O
import System.Exit (exitFailure)
import System.IO (stderr)
import UnliftIO (catchAny, displayException)
import Prelude

-- | treefmtが渡すファイルは受け取りますが使いません。
-- 渡されたファイルに関わらず全てのcabalファイルを整形するためです。
optionsParser :: O.Parser ()
optionsParser =
  void . O.many . O.strArgument @Text $
    O.metavar "FILE..."
      <> O.help "Ignored. treefmt passes the changed files."

parserInfo :: O.ParserInfo ()
parserInfo =
  O.info (O.helper <*> optionsParser) $
    O.fullDesc
      <> O.progDesc "Format all of the cabal files tracked by Git with cabal-gild."

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
--
-- treefmtから実行するので、
-- himariの編集で`nix fmt`が動かなくならないように、
-- このパッケージはhimariに依存させずに書いています。
main :: IO ()
main = do
  O.execParser parserInfo
  run `catchAny` \exception -> do
    TO.hPutStrLn stderr . T.pack $ displayException exception
    exitFailure
