-- | Run the test executable itself as a child process to test the standard IO functions.
--
-- The print formatter of sandwich writes to 'stdout' from another thread while tests run.
-- Replacing 'stdout' in the test process could capture the output of the formatter,
-- and a Latin-1 'stdout' could fail to encode its non-ASCII labels,
-- so the standard handles are replaced only in a child process.
module Himari.StdioChild
  ( StdioAction (..)
  , lookupStdioChild
  , runStdioAction
  , runStdioChild
  ) where

import Data.ByteString.Lazy qualified as BL
import Himari
import System.IO (hSetEncoding, hSetNewlineMode, latin1, noNewlineTranslation)
import System.Process.Typed qualified as P

-- | The standard IO function that the child process runs.
data StdioAction
  = PutStr
  | PutStrLn
  | Interact
  | GetLine
  | GetContents
  deriving (Bounded, Enum, Eq, Show)

-- | The value of 'childEnvName' is not the name of any 'StdioAction'.
newtype UnknownStdioAction = UnknownStdioAction String
  deriving (Show)

instance Exception UnknownStdioAction

-- | The environment variable that tells the test executable to run as a child process.
-- Its value is the name of the 'StdioAction' to run.
childEnvName :: String
childEnvName = "HIMARI_TEST_STDIO_CHILD"

-- | The 'StdioAction' to run if the test executable runs as a child process.
lookupStdioChild :: (MonadIO m, MonadThrow m) => m (Maybe StdioAction)
lookupStdioChild = lookupEnv childEnvName >>= traverse parse
 where
  parse name =
    maybe (throwM $ UnknownStdioAction name) pure $
      lookup name [(show action, action) | action <- [minBound .. maxBound]]

-- | Run the action with Latin-1 as the encoding of 'stdin' and 'stdout'.
-- A function that reads or writes UTF-8 regardless of the encoding of the handle
-- fails to decode the byte @0xe9@ or encodes @'\\xe9'@ in two bytes.
-- Newline translation is disabled so that the output is the same on Windows.
-- The functions that read write what they read with 'putStr',
-- which 'PutStr' tests on its own.
runStdioAction :: StdioAction -> IO ()
runStdioAction action = do
  for_ [stdin, stdout] $ \h -> do
    hSetEncoding h latin1
    hSetNewlineMode h noNewlineTranslation
  case action of
    PutStr -> putStr "\xe9"
    PutStrLn -> putStrLn "\xe9"
    Interact -> interact id
    GetLine -> getLine >>= putStr
    GetContents -> getContents >>= putStr

-- | Run the action in a child process with the input as its 'stdin',
-- and return what it writes to 'stdout'.
-- Throw an exception if the child process fails.
runStdioChild :: (MonadIO m) => StdioAction -> ByteString -> m ByteString
runStdioChild action input = do
  executable <- getExecutablePath
  environment <- getEnvironment
  let config =
        P.proc executable []
          & P.setEnv ((childEnvName, show action) : environment)
          & P.setStdin (P.byteStringInput $ BL.fromStrict input)
  BL.toStrict <$> P.readProcessStdout_ config
