module Spec.Himari.LoggerSpec (tests) where

import Himari
import Test.Sandwich

tests :: TopSpec
tests = describe "Logger" $ do
  describe "reportExitFailure" $ do
    it "logs the exception with displayException at the error level" $ do
      (_, logs) <- runCapturingLog (reportExitFailure ConfigFailure :: Himari SimpleEnv ())
      logs `shouldBe` [(LevelError, "configuration is missing")]

    it "throws ExitFailure 1" $ do
      (result, _) <- runCapturingLog (reportExitFailure ConfigFailure :: Himari SimpleEnv ())
      result `shouldBe` Left (ExitFailure 1)

    it "handles each expected failure type when handle is stacked" $ do
      let handleFailures :: Himari SimpleEnv () -> Himari SimpleEnv ()
          handleFailures =
            handle (reportExitFailure @ConfigFailure) . handle (reportExitFailure @ApiFailure)
      configResult <- runCapturingLog (handleFailures (throwM ConfigFailure))
      configResult `shouldBe` (Left (ExitFailure 1), [(LevelError, "configuration is missing")])
      apiResult <- runCapturingLog (handleFailures (throwM ApiFailure))
      apiResult `shouldBe` (Left (ExitFailure 1), [(LevelError, "API returned an error")])

-- | テストで投げる、設定が揃わないことを表す想定している失敗。
data ConfigFailure = ConfigFailure
  deriving (Eq, Show)

instance Exception ConfigFailure where
  displayException ConfigFailure = "configuration is missing"

-- | テストで投げる、APIが失敗したことを表す想定している失敗。
data ApiFailure = ApiFailure
  deriving (Eq, Show)

instance Exception ApiFailure where
  displayException ApiFailure = "API returned an error"

-- | アクションを実行して、
-- 投げられた`ExitCode`と出力されたログを返します。
runCapturingLog :: (MonadIO m) => Himari SimpleEnv a -> m (Either ExitCode a, [(LogLevel, Text)])
runCapturingLog action = liftIO $ do
  logs <- newIORef []
  let captureLog _loc _src level msg =
        atomicModifyIORef' logs (\captured -> (captured <> [(level, convert (fromLogStr msg))], ()))
  result <- try (runSimpleEnvWith captureLog action)
  captured <- readIORef logs
  pure (result, captured)
