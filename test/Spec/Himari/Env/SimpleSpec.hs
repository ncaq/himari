{-# LANGUAGE TemplateHaskell #-}

module Spec.Himari.Env.SimpleSpec (tests) where

import Data.ByteString qualified as B
import GHC.IO.Handle (hDuplicate, hDuplicateTo)
import Himari

-- sandwichの`logError`はTemplate Haskellを使わない別の関数で、
-- `Himari`がre-exportしているmonad-loggerの`logError`と名前が衝突します。
import Test.Sandwich hiding (logError)

tests :: TopSpec
tests = describe "Simple" $ do
  -- テスト実行時に実際のターミナルへログを出力すると、
  -- Errorなどがログディスプレイでハイライトされて紛らわしいので、
  -- ログの出力を検証しないテストでは`runSimpleNoLogEnv`で出力を破棄する。
  describe "logging" $ do
    it "outputs debug level logs" . runSimpleNoLogEnv $ do
      $(logDebug) "debug message"

    it "outputs info level logs" . runSimpleNoLogEnv $ do
      $(logInfo) "info message"

    it "outputs warning level logs" . runSimpleNoLogEnv $ do
      $(logWarn) "warning message"

    it "outputs error level logs" . runSimpleNoLogEnv $ do
      $(logError) "error message"

    it "handles multiple log calls" . runSimpleNoLogEnv $ do
      $(logInfo) "first log"
      $(logInfo) "second log"
      $(logDebug) "third log"

    it "works with monadic composition" $ do
      result <- runSimpleNoLogEnv $ do
        $(logInfo) "starting computation"
        let x = 20 :: Int
        $(logDebug) ("intermediate value: " <> convert (show x))
        let y = x + 22
        $(logInfo) "computation complete"
        pure y
      result `shouldBe` 42

    it "supports monad-logger functions" . runSimpleNoLogEnv $ do
      logInfoN "using logInfoN"
      logDebugN "using logDebugN"
      logWarnN "using logWarnN"

  describe "custom log output" $ do
    it "can capture log messages" $ do
      chan :: TChan Text <- newTChanIO
      let customLogOutput _loc _src _level msg = do
            let msgText = convert (fromLogStr msg)
            atomically $ writeTChan chan msgText
      runSimpleEnvWith customLogOutput $ do
        $(logInfo) "custom output test"
      message <- atomically $ readTChan chan
      message `shouldBe` "custom output test"

    it "captures log level information" $ do
      chan :: TChan (Text, LogLevel) <- newTChanIO
      let customLogOutput _loc _src level msg = do
            let msgText = convert (fromLogStr msg)
            atomically $ writeTChan chan (msgText, level)
      runSimpleEnvWith customLogOutput $ do
        $(logError) "error log"
        $(logWarn) "warning log"
      msg1 <- atomically $ readTChan chan
      msg2 <- atomically $ readTChan chan
      [msg1, msg2] `shouldBe` [("error log", LevelError), ("warning log", LevelWarn)]

  describe "log level" $ do
    it "runSimpleEnv drops debug level logs by default" $ do
      (_, output) <- captureStderr $ runSimpleEnv logAllLevels
      filter (`B.isInfixOf` output) allLevelMessages
        `shouldBe` ["info message", "warn message", "error message", "other message"]

    it "runSimpleEnvWith defaultLogAction outputs debug level logs" $ do
      (_, output) <- captureStderr $ runSimpleEnvWith defaultLogAction logAllLevels
      filter (`B.isInfixOf` output) allLevelMessages `shouldBe` allLevelMessages

    it "mkSimpleEnv outputs debug level logs when logAction is replaced" $ do
      (_, output) <- captureStderr $ do
        env <- set logAction defaultLogAction <$> mkSimpleEnv
        runHimari env logAllLevels
      filter (`B.isInfixOf` output) allLevelMessages `shouldBe` allLevelMessages

    it "logActionWithMinLevel LevelInfo drops only debug level logs" $ do
      received <- collectLogLevels $ logActionWithMinLevel LevelInfo
      received `shouldBe` [LevelInfo, LevelWarn, LevelError, LevelOther "custom"]

    it "logActionWithMinLevel LevelDebug outputs all level logs" $ do
      received <- collectLogLevels $ logActionWithMinLevel LevelDebug
      received `shouldBe` [LevelDebug, LevelInfo, LevelWarn, LevelError, LevelOther "custom"]

    it "logActionWithMinLevel LevelWarn drops debug and info level logs" $ do
      received <- collectLogLevels $ logActionWithMinLevel LevelWarn
      received `shouldBe` [LevelWarn, LevelError, LevelOther "custom"]

  describe "basic execution" $ do
    it "executes actions successfully" $ do
      result <- runSimpleEnv $ pure (42 :: Int)
      result `shouldBe` 42

    it "can access and use the environment" $ do
      result <- runSimpleNoLogEnv $ do
        $(logInfo) "computing result"
        pure (10 + 32 :: Int)
      result `shouldBe` 42

  describe "Magnify instance" $ do
    it "works with magnify to access a sub-environment" $ do
      let
        -- 小さな環境 (Text) を要求するアクション
        subAction :: Himari Text Text
        subAction = do
          env <- ask
          pure $ env <> " world"
        -- 大きな環境 (Int, Text)
        bigEnv :: (Int, Text)
        bigEnv = (100, "hello")
      -- (Int, Text) の環境下で、_2 レンズを使って Text にズームして実行
      -- これがコンパイル・実行できれば Effect IO へのマッピングは成功している
      result <- runHimari bigEnv $ magnify _2 subAction
      result `shouldBe` "hello world"

-- | Debug、Info、Warn、Error、Otherのログを1つずつ順に出力します。
logAllLevels :: Himari SimpleEnv ()
logAllLevels = do
  $(logDebug) "debug message"
  $(logInfo) "info message"
  $(logWarn) "warn message"
  $(logError) "error message"
  logOtherN (LevelOther "custom") "other message"

-- | `logAllLevels`が出力するメッセージ。
allLevelMessages :: [ByteString]
allLevelMessages =
  [ "debug message"
  , "info message"
  , "warn message"
  , "error message"
  , "other message"
  ]

-- | `logAllLevels`のログを、
-- 記録用の`LogAction`を渡した関数で変換したものに出力して、
-- 記録用の`LogAction`まで届いたログのレベルを順に返します。
collectLogLevels :: (MonadIO m) => (LogAction -> LogAction) -> m [LogLevel]
collectLogLevels wrap = do
  ref <- newIORef []
  let record _loc _src level _msg = modifyIORef' ref (level :)
  runSimpleEnvWith (wrap record) logAllLevels
  reverse <$> readIORef ref

-- | アクションの実行中に標準エラー出力へ書き込まれた内容を捕まえます。
-- `runSimpleEnv`のように出力先を差し替えられない処理の出力を検査するために使います。
-- 捕まえた内容は実際のターミナルには出力しません。
captureStderr :: (MonadUnliftIO m) => m a -> m (a, ByteString)
captureStderr action =
  withSystemTempFile "stderr.log" $ \path tmp -> do
    buffering <- hGetBuffering stderr
    let redirect = liftIO do
          hFlush stderr
          saved <- hDuplicate stderr
          hDuplicateTo tmp stderr
          pure saved
        restore saved = liftIO do
          hFlush stderr
          hDuplicateTo saved stderr
          hSetBuffering stderr buffering
          hClose saved
    result <- bracket redirect restore $ const action
    hClose tmp
    output <- liftIO $ B.readFile path
    pure (result, output)
