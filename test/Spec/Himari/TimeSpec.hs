-- | Tests for "Himari.Time".
module Spec.Himari.TimeSpec (tests) where

import Himari
import Test.QuickCheck
import Test.Sandwich
import Test.Sandwich.QuickCheck

tests :: TopSpec
tests = describe "Time" . introduceQuickCheck $ do
  describe "nominalDiffTimeToMicroseconds" $ do
    describe "boundary values" $ do
      it "converts whole seconds" $ do
        nominalDiffTimeToMicroseconds 60 `shouldBe` 60_000_000

      it "converts fractional seconds" $ do
        nominalDiffTimeToMicroseconds 1.5 `shouldBe` 1_500_000
        nominalDiffTimeToMicroseconds 0.05 `shouldBe` 50_000

      it "returns 0 for 0" $ do
        nominalDiffTimeToMicroseconds 0 `shouldBe` 0

      it "keeps a whole number of microseconds" $ do
        nominalDiffTimeToMicroseconds (fromPicoseconds 1_000_000) `shouldBe` 1

      it "rounds up a fraction finer than a microsecond" $ do
        nominalDiffTimeToMicroseconds 0.0000001 `shouldBe` 1
        nominalDiffTimeToMicroseconds (fromPicoseconds 1) `shouldBe` 1
        nominalDiffTimeToMicroseconds (fromPicoseconds 1_000_001) `shouldBe` 2

      it "returns 0 for negative lengths" $ do
        nominalDiffTimeToMicroseconds (-1) `shouldBe` 0
        nominalDiffTimeToMicroseconds (fromPicoseconds (-1)) `shouldBe` 0
        nominalDiffTimeToMicroseconds (-1e30) `shouldBe` 0

      it "returns maxBound for the longest length that fits in Int" $ do
        nominalDiffTimeToMicroseconds (fromMicroseconds maxBound) `shouldBe` maxBound

      it "returns maxBound for lengths too long for Int" $ do
        nominalDiffTimeToMicroseconds (fromPicoseconds (maxPicoseconds + 1)) `shouldBe` maxBound
        nominalDiffTimeToMicroseconds 1e30 `shouldBe` maxBound

    describe "with functions that take microseconds" $ do
      it "builds a retry policy from lengths in seconds" $ do
        let policy =
              limitRetriesByCumulativeDelay
                (nominalDiffTimeToMicroseconds 1)
                (constantDelay (nominalDiffTimeToMicroseconds 0.3))
        fmap snd (runIdentity (simulatePolicy 4 policy))
          `shouldBe` [Just 300_000, Just 300_000, Just 300_000, Nothing, Nothing]

      it "makes timeout give up immediately for a negative length" $ do
        -- `timeout`は負の値を受け取ると時間制限なしでアクションを実行するので、
        -- 0に丸められていなければアクションの結果が返ります。
        result <- liftIO $ timeout (nominalDiffTimeToMicroseconds (-1)) (pure ())
        result `shouldBe` Nothing

    describe "QuickCheck properties" $ do
      prop "keeps a whole number of microseconds in the range of Int"
        . forAll (chooseInt (0, maxBound))
        $ \n -> nominalDiffTimeToMicroseconds (fromMicroseconds n) == n

      prop "rounds up to the nearest microsecond in the range of Int"
        . forAll (chooseInteger (0, maxPicoseconds))
        $ \picoseconds ->
          let microseconds = toInteger (nominalDiffTimeToMicroseconds (fromPicoseconds picoseconds))
           in picoseconds <= microseconds * 1_000_000
                && microseconds * 1_000_000 < picoseconds + 1_000_000

      prop "returns 0 for lengths that are not positive"
        . forAll (chooseInteger (-farPicoseconds, 0))
        $ \picoseconds -> nominalDiffTimeToMicroseconds (fromPicoseconds picoseconds) == 0

      prop "returns maxBound for lengths too long for Int"
        . forAll (chooseInteger (maxPicoseconds + 1, farPicoseconds))
        $ \picoseconds -> nominalDiffTimeToMicroseconds (fromPicoseconds picoseconds) == maxBound

      prop "returns 0 exactly when the length is not positive"
        . forAll genNominalDiffTime
        $ \duration -> (nominalDiffTimeToMicroseconds duration == 0) == (duration <= 0)

      prop "is monotonic"
        . forAll ((,) <$> genNominalDiffTime <*> genNominalDiffTime)
        $ \(a, b) ->
          nominalDiffTimeToMicroseconds (min a b) <= nominalDiffTimeToMicroseconds (max a b)

-- | The longest length of time in picoseconds that fits in 'Int' as microseconds.
maxPicoseconds :: Integer
maxPicoseconds = toInteger (maxBound :: Int) * 1_000_000

-- | A length of time in picoseconds far beyond 'maxPicoseconds'.
farPicoseconds :: Integer
farPicoseconds = maxPicoseconds * 1_000

-- | Make a length of time from picoseconds, the precision of 'NominalDiffTime'.
fromPicoseconds :: Integer -> NominalDiffTime
fromPicoseconds = secondsToNominalDiffTime . MkFixed

-- | Make a length of time from microseconds.
fromMicroseconds :: Int -> NominalDiffTime
fromMicroseconds n = fromPicoseconds (toInteger n * 1_000_000)

-- | Generate lengths of time around 0, in the range of 'Int' as microseconds, and beyond it.
genNominalDiffTime :: Gen NominalDiffTime
genNominalDiffTime =
  fromPicoseconds
    <$> oneof
      [ chooseInteger (-2_000_000, 2_000_000)
      , chooseInteger (-maxPicoseconds, maxPicoseconds)
      , chooseInteger (-farPicoseconds, farPicoseconds)
      ]
