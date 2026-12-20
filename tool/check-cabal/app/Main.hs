-- | パッケージごとに`cabal check`を実行するコマンド。
module Main (main) where

import CheckCabal
import Data.Text qualified as T
import Data.Text.IO.Utf8 qualified as TO
import Options.Applicative qualified as O
import System.Exit (exitFailure)
import System.IO (stderr)
import UnliftIO (catchAny, displayException)
import Prelude

optionsParser :: O.Parser [FilePath]
optionsParser =
  O.many . O.strArgument $
    O.metavar "FILE..."
      <> O.help "Cabal files of the packages to check. The current directory by default."

parserInfo :: O.ParserInfo [FilePath]
parserInfo =
  O.info (O.helper <*> optionsParser) $
    O.fullDesc
      <> O.progDesc "Run cabal check in the directory of each cabal file."

-- | 失敗の内容を標準エラー出力に書いて異常終了します。
--
-- treefmtから実行するので、
-- himariの編集で`nix fmt`が動かなくならないように、
-- このパッケージはhimariに依存させずに書いています。
main :: IO ()
main = do
  files <- O.execParser parserInfo
  run files `catchAny` \exception -> do
    TO.hPutStrLn stderr . T.pack $ displayException exception
    exitFailure
