-- | Keep the @reexported-modules@ of @himari.cabal@ in sync with
-- the qualified import aliases of @.hlint.yaml@.
-- The hlint rules make projects import these modules qualified,
-- so himari re-exports them and the projects do not need to depend on their packages.
-- himari also re-exports the modules from which it hides common names,
-- so the projects can import the hidden names without depending on their packages.
module Spec.ReexportedModulesSpec (tests) where

import Data.Set qualified as Set
import Data.Text qualified as T
import Data.Text.IO.Utf8 qualified as T
import Data.Yaml qualified as Yaml
import Himari
import Test.Sandwich

tests :: TopSpec
tests =
  describe "reexported-modules of himari.cabal"
    . it "should be the non-base modules with an alias and the modules with hidden names"
    $ do
      aliased <- loadAliasedModules
      reexported <- loadReexportedModules
      reexported `shouldBe` ((aliased `Set.difference` baseModules) `Set.union` hiddenNameModules)

-- | Modules of @base@ that have a qualified import alias.
-- They are not re-exported, because every project depends on @base@.
baseModules :: Set Text
baseModules =
  Set.fromList
    [ "Data.Char"
    , "Data.List"
    , "Data.List.NonEmpty"
    ]

-- | Modules from which himari hides common names that conflict with popular libraries.
-- They do not have a qualified import alias,
-- but they are re-exported so that projects can import the hidden names from them.
hiddenNameModules :: Set Text
hiddenNameModules =
  Set.fromList
    [ "Control.Lens"
    , "Text.Casing"
    ]

-- | A rule of @.hlint.yaml@.
newtype Rule = Rule
  { modules :: Maybe [ModuleRule]
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON Rule

-- | A module rule of @.hlint.yaml@.
data ModuleRule = ModuleRule
  { name :: Text
  , alias :: Maybe Text
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON ModuleRule where
  parseJSON = withObject "ModuleRule" $ \o -> ModuleRule <$> o .: "name" <*> o .:? "as"

-- | Modules that @.hlint.yaml@ requires to be imported qualified with an alias.
loadAliasedModules :: (MonadIO m) => m (Set Text)
loadAliasedModules =
  liftIO (Yaml.decodeFileEither ".hlint.yaml") >>= \case
    Right (rules :: [Rule]) ->
      pure $
        Set.fromList
          [ moduleRule.name
          | rule <- rules
          , moduleRule <- fold rule.modules
          , isJust moduleRule.alias
          ]
    Left err ->
      expectationFailure $
        "failed to parse .hlint.yaml: " <> Yaml.prettyPrintParseException err

-- | Modules listed in the @reexported-modules@ field of @himari.cabal@.
-- The field lists one module per line,
-- so it ends at the first line that is not indented deeper than the field.
loadReexportedModules :: (MonadIO m) => m (Set Text)
loadReexportedModules = do
  source <- liftIO $ T.readFile "himari.cabal"
  case break isField (T.lines source) of
    (_, field : rest) ->
      pure . Set.fromList . filter (not . T.null) $
        listedModule (T.drop 1 (T.dropWhile (/= ':') field))
          : fmap listedModule (takeWhile (isDeeperThan field) rest)
    (_, []) -> expectationFailure "himari.cabal does not have reexported-modules"
 where
  isField line = "reexported-modules:" `T.isPrefixOf` T.stripStart line
  isDeeperThan field line = not (T.null (T.strip line)) && indent line > indent field
  indent = T.length . T.takeWhile (== ' ')
  listedModule = T.strip . T.dropWhileEnd (== ',') . T.strip . fst . T.breakOn "--"
