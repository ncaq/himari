-- | Helpers to run hlint on a sample file and assert on its structured output.
-- Assertions are keyed on declaration names instead of substrings of the whole output,
-- so a warning for one declaration can never satisfy an expectation for another one.
module HlintRunner
  ( Sample
  , HasSample
  , withSample
  , loadRestrictedFunctionNames
  , shouldWarnFunction
  , shouldWarnFunctionOnce
  , shouldNotWarnFunctionIn
  , shouldSuggestIn
  , shouldNotSuggestIn
  , shouldWarnExtension
  ) where

import Data.Text qualified as T
import Data.Text.IO.Utf8 qualified as T
import Data.Yaml qualified as Yaml
import Himari
import Test.Sandwich

-- | A single hint reported by @hlint --json@.
data Idea = Idea
  { decl :: [Text]
  -- ^ Names of the declarations the hint belongs to.
  , severity :: Text
  -- ^ Severity of the hint. hlint reports a file it failed to parse as @Error@.
  , hint :: Text
  -- ^ Title of the hint such as @Avoid restricted function@.
  , from :: Text
  -- ^ Source fragment the hint points at.
  , note :: [Text]
  -- ^ Notes of the hint. The message of a restriction rule ends up here.
  , startLine :: Int
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON Idea

-- | A sample file together with the hints hlint reported for it.
data Sample = Sample
  { path :: FilePath
  , source :: Text
  , ideas :: [Idea]
  }
  deriving stock (Eq, Generic, Show)

-- | Run hlint with the project's @.hlint.yaml@ on a sample file.
-- hlint exits with a failure code when it reports hints, so the exit code is ignored.
-- A sample hlint failed to parse is rejected here,
-- because hlint reports nothing but the parse error for it
-- and every negative expectation on it would pass without checking anything.
loadSample :: (MonadIO m) => FilePath -> m Sample
loadSample path = do
  source <- liftIO $ T.readFile path
  (_, stdoutOutput, stderrOutput) <- readProcess $ proc "hlint" ["--json", path]
  case eitherDecode stdoutOutput of
    Right ideas -> case filter (\idea -> idea.severity == "Error") ideas of
      [] -> pure Sample{path, source, ideas}
      errors ->
        expectationFailure $
          "hlint reported errors for " <> path <> ": " <> show errors
    Left err ->
      expectationFailure $
        "failed to parse hlint output for "
          <> path
          <> ": "
          <> err
          <> "\n"
          <> T.unpack (convert stderrOutput)

-- | Label of the sample shared by 'withSample'.
sampleLabel :: Label "sample" Sample
sampleLabel = Label

-- | A test context that has the sample shared by 'withSample'.
type HasSample context = HasLabel context "sample" Sample

-- | Run hlint once on a file of @test/HlintSamples@ and share the result among the tests.
-- The expectations of this module read the sample from the test context.
withSample
  :: FilePath -> SpecFree (LabelValue "sample" Sample :> context) IO () -> SpecFree context IO ()
withSample name =
  introduce
    ("hlint " <> name)
    sampleLabel
    (loadSample ("test/HlintSamples/" <> name))
    (const (pure ()))

-- | A rule of @.hlint.yaml@.
-- Only the function restrictions are read, the other kinds of rules have no @functions@ key.
newtype Rule = Rule
  { functions :: Maybe [FunctionRestriction]
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON Rule

-- | A function restriction of @.hlint.yaml@.
newtype FunctionRestriction = FunctionRestriction
  { name :: Text
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON FunctionRestriction

-- | Names of all the functions restricted by the project's @.hlint.yaml@.
loadRestrictedFunctionNames :: (MonadIO m) => m [Text]
loadRestrictedFunctionNames =
  liftIO (Yaml.decodeFileEither ".hlint.yaml") >>= \case
    Right (rules :: [Rule]) ->
      pure [restriction.name | rule <- rules, restriction <- fold rule.functions]
    Left err ->
      expectationFailure $
        "failed to parse .hlint.yaml: " <> Yaml.prettyPrintParseException err

-- | Fail unless the sample defines the declaration.
-- This keeps negative expectations from passing vacuously
-- when a declaration is renamed or removed from the sample.
shouldDefine :: (HasCallStack, MonadIO m) => Sample -> Text -> m ()
shouldDefine sample declName =
  unless (any (T.isPrefixOf (declName <> " ::")) (T.lines sample.source)) . expectationFailure $
    sample.path <> " does not define " <> T.unpack declName

restrictedFunctionHint :: Text
restrictedFunctionHint = "Avoid restricted function"

-- | Restricted function warnings reported inside the declaration.
restrictedFunctionsIn :: Text -> Sample -> [Idea]
restrictedFunctionsIn declName sample =
  filter (\idea -> idea.hint == restrictedFunctionHint && declName `elem` idea.decl) sample.ideas

-- | Expect exactly one restricted function warning for the function inside the declaration.
expectSingleWarning
  :: (HasCallStack, HasSample context) => Text -> Text -> ExampleT context IO Idea
expectSingleWarning declName function = do
  sample <- getContext sampleLabel
  sample `shouldDefine` declName
  case filter (\idea -> idea.from == function) (restrictedFunctionsIn declName sample) of
    [idea] -> pure idea
    found ->
      expectationFailure $
        "expected exactly one restricted function warning for "
          <> T.unpack function
          <> " in "
          <> T.unpack declName
          <> ", but got "
          <> show found

-- | Expect the function used inside the declaration to be warned
-- with a message that contains the fragment.
shouldWarnFunction
  :: (HasCallStack, HasSample context) => Text -> Text -> Text -> ExampleT context IO ()
shouldWarnFunction declName function fragment = do
  idea <- expectSingleWarning declName function
  idea.note `shouldContainPredicate` T.isInfixOf fragment

-- | Expect the function used inside the declaration to be warned with a single message.
-- hlint concatenates the messages of all matching rules without any separator,
-- so the message of a function matched by several rules contains the marker more than once.
shouldWarnFunctionOnce
  :: (HasCallStack, HasSample context) => Text -> Text -> Text -> ExampleT context IO ()
shouldWarnFunctionOnce declName function marker = do
  idea <- expectSingleWarning declName function
  fmap (T.count marker) idea.note `shouldBe` [1]

-- | Expect no restricted function warning inside the declaration.
shouldNotWarnFunctionIn :: (HasCallStack, HasSample context) => Text -> ExampleT context IO ()
shouldNotWarnFunctionIn declName = do
  sample <- getContext sampleLabel
  sample `shouldDefine` declName
  restrictedFunctionsIn declName sample `shouldBe` []

-- | Expect a hint with the given title inside the declaration.
shouldSuggestIn :: (HasCallStack, HasSample context) => Text -> Text -> ExampleT context IO ()
shouldSuggestIn declName hintTitle = do
  sample <- getContext sampleLabel
  sample `shouldDefine` declName
  filter (\idea -> declName `elem` idea.decl) sample.ideas
    `shouldContainPredicate` (\idea -> idea.hint == hintTitle)

-- | Expect no hint with the given title inside the declaration.
shouldNotSuggestIn :: (HasCallStack, HasSample context) => Text -> Text -> ExampleT context IO ()
shouldNotSuggestIn declName hintTitle = do
  sample <- getContext sampleLabel
  sample `shouldDefine` declName
  filter (\idea -> declName `elem` idea.decl && idea.hint == hintTitle) sample.ideas `shouldBe` []

-- | Expect the language extension to be reported as restricted.
shouldWarnExtension :: (HasCallStack, HasSample context) => Text -> ExampleT context IO ()
shouldWarnExtension extension = do
  sample <- getContext sampleLabel
  filter (\idea -> idea.hint == "Avoid restricted extensions") sample.ideas
    `shouldContainPredicate` (\idea -> ("LANGUAGE " <> extension <> " ") `T.isInfixOf` idea.from)
