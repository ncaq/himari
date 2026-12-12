{-# LANGUAGE TemplateHaskell #-}

module Spec.Himari.Env.SimpleSpec (tests) where

import Data.Text qualified as T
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

  describe "capturing log output" $ do
    it "collects logs with their levels in output order" $ do
      (result, logs) <- runSimpleCapturingEnv $ do
        $(logDebug) "debug log"
        $(logInfo) "info log"
        $(logWarn) "warning log"
        $(logError) "error log"
        pure (42 :: Int)
      result `shouldBe` Right 42
      logs
        `shouldBe` [ CapturedLog LevelDebug "debug log"
                   , CapturedLog LevelInfo "info log"
                   , CapturedLog LevelWarn "warning log"
                   , CapturedLog LevelError "error log"
                   ]

    it "returns the logs collected before exiting with ExitCode" $ do
      (result, logs) <- runSimpleCapturingEnv $ do
        $(logInfo) "before exit"
        throwM $ ExitFailure 3
        $(logInfo) "after exit"
      result `shouldBe` Left (ExitFailure 3)
      logs `shouldBe` [CapturedLog LevelInfo "before exit"]

    it "propagates exceptions other than ExitCode" $ do
      let exception = userError "not an exit code"
      runSimpleCapturingEnv (throwM exception :: Himari SimpleEnv ())
        `shouldThrow` (== exception)

    it "replaces invalid UTF-8 bytes in messages" $ do
      (_, logs) <- runSimpleCapturingEnv $ do
        logWithoutLoc "" LevelInfo ("invalid \xff" :: ByteString)
      logs `shouldBe` [CapturedLog LevelInfo "invalid \xfffd"]

    it "does not lose logs written concurrently from multiple threads" $ do
      let threadCount = 8 :: Int
          logCountPerThread = 1000 :: Int
          threadPrefix thread = "thread " <> convert (show thread) <> ": "
          message thread n = threadPrefix thread <> convert (show n)
      (result, logs) <- runSimpleCapturingEnv $ do
        forConcurrently_ [1 .. threadCount] $ \thread ->
          forM_ [1 .. logCountPerThread] $ \n ->
            logInfoN $ message thread n
      result `shouldBe` Right ()
      length logs `shouldBe` (threadCount * logCountPerThread)
      let messages = fmap (.capturedLogMessage) logs
      -- 各スレッドのログは、
      -- 他のスレッドのログと混ざっても、
      -- そのスレッドで出力した順に並んでいる必要があります。
      forM_ [1 .. threadCount] $ \thread ->
        filter (T.isPrefixOf $ threadPrefix thread) messages
          `shouldBe` fmap (message thread) [1 .. logCountPerThread]

    it "can be combined with runSimpleEnvWith through withCapturingLogAction" $ do
      (result, logs) <- withCapturingLogAction $ \logAction' ->
        runSimpleEnvWith logAction' $ do
          $(logInfo) "first log"
          $(logWarn) "second log"
          pure (42 :: Int)
      result `shouldBe` 42
      logs
        `shouldBe` [ CapturedLog LevelInfo "first log"
                   , CapturedLog LevelWarn "second log"
                   ]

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
