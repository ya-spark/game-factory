import 'package:flutter/widgets.dart';

/// Stable widget keys for tests and automation. Rule: every interactive widget and key
/// element gets an ID here; tests must find widgets by these keys, never by text or position.
abstract final class TestIds {
  // Profile picker (who is playing)
  static Key pickerChild(String id) => Key('picker.child.$id');
  static const pickerAdd = Key('picker.add');
  static const pickerParent = Key('picker.parent');
  static const pickerNickname = Key('picker.nickname');
  static Key pickerAvatar(String id) => Key('picker.avatar.$id');
  static Key pickerYear(int y) => Key('picker.year.$y');
  static const pickerSave = Key('picker.save');

  // Parent area (behind the gate)
  static const parentArea = Key('parent.area');
  static Key parentChild(String id) => Key('parent.child.$id');
  static const parentYear = Key('parent.year');
  static Key parentYearOption(int y) => Key('parent.year.$y');
  static const parentLockNone = Key('parent.lock.none');
  static const parentLockGame = Key('parent.lock.game');
  static const parentLockStudy = Key('parent.lock.study');
  static const parentReport = Key('parent.report');
  static const parentDelete = Key('parent.delete');
  static const parentDeleteConfirm = Key('parent.delete.confirm');
  static const parentWifiOnly = Key('parent.wifiOnly');

  /// Parent area "Goals and reminders" (C4).
  static const parentGoalsSection = Key('parent.goals.section');
  static Key parentGoalPreset(String name) => Key('parent.goals.preset.$name');
  static const parentGoalSummary = Key('parent.goals.summary');
  static const parentRemindersSwitch = Key('parent.reminders.switch');
  static const parentReminderTime = Key('parent.reminders.time');
  static Key parentReminderTimeOption(int minutes) =>
      Key('parent.reminders.time.$minutes');
  static Key parentReminderDay(int weekday) =>
      Key('parent.reminders.day.$weekday');
  static const parentRemindersDenied = Key('parent.reminders.denied');
  static const parentAllYears = Key('parent.allYears');
  static const parentRestore = Key('parent.restore');
  static Key parentPackPreview(String id) => Key('parent.pack.preview.$id');
  static Key parentBundleBuy(String id) => Key('parent.bundle.buy.$id');
  static const unlockScreen = Key('unlock.screen');
  static const unlockRestore = Key('unlock.restore');
  static Key yearBuy(String id) => Key('unlock.buy.$id');
  static Key yearProduct(String id) => Key('parent.year.$id');
  static Key lockedTopic(String id) => Key('topic.locked.$id');
  static Key parentPackBuy(String id) => Key('parent.pack.buy.$id');
  static Key parentPackDownload(String id) => Key('parent.pack.download.$id');
  static const parentMobileConfirm = Key('parent.mobile.confirm');
  static const parentMobileCancel = Key('parent.mobile.cancel');

  // Home
  static const homeHub = Key('home.hub');
  static const shopFreeze = Key('shop.freeze');
  static const homePlay = Key('home.play');
  static const homeDailyReward = Key('home.dailyReward');
  static const homeChallenges = Key('home.challenges');
  static const homeShop = Key('home.shop');
  static const homeSettings = Key('home.settings');
  static const homeCoins = Key('home.coins');
  static const homeBestScore = Key('home.bestScore');
  static const homeStreak = Key('home.streak');

  // Game
  static const gameWidget = Key('game.widget');
  static const gameScore = Key('game.score');
  static const gameBest = Key('game.best');
  static const gameBack = Key('game.back');
  static const gameOverDialog = Key('game.over.dialog');
  static const gameOverRevive = Key('game.over.revive');
  static const gameOverShare = Key('game.over.share');
  static const gameOverPanel = Key('game.over.panel');
  static const gameOverView = Key('game.over.view');

  // Parent gate (before every real-money purchase)
  static const gateDialog = Key('gate.dialog');
  static const gateAnswer = Key('gate.answer');
  static const gateSubmit = Key('gate.submit');
  static const gateCancel = Key('gate.cancel');
  static const gameOverRevivesLeft = Key('game.over.revivesLeft');
  static const gameOverRetry = Key('game.over.retry');
  static const gameOverHome = Key('game.over.home');
  static const gameBanner = Key(
    'game.banner',
  ); // post_game banner (game-over panel)
  static const menuBanner = Key('menu.banner');
  static const quizSpeak = Key('quiz.speak');
  static const quizSpeakOptions = Key('quiz.speakOptions');
  static const quizSpeakExplanation = Key('quiz.speakExplanation');
  static const gameStreak = Key('game.streak');
  static const gameCombo = Key('game.combo');
  static const gameRush = Key('game.rush');

  // Daily reward
  static const dailyClaim = Key('daily.claim');
  static const dailyStreak = Key('daily.streak');
  static Key dailyDay(int i) => Key('daily.day.$i');

  // Challenges / achievements
  static Key challengeTile(int i) => Key('challenge.tile.$i');
  static Key achievementTile(String id) => Key('achievement.$id');
  static Key achievementShare(String id) => Key('achievement.share.$id');

  // Shop
  static const shopRestore = Key('shop.restore');
  static const shopUnavailable = Key('shop.unavailable');
  static Key shopBuy(String productId) => Key('shop.buy.$productId');

  // Settings
  static const settingsSound = Key('settings.sound');
  static const settingsVibration = Key('settings.vibration');
  static const settingsReminders = Key('settings.reminders');
  static const settingsPrivacy = Key('settings.privacy');
  static const settingsAdChoices = Key('settings.adChoices'); // web only (X2b)
  static Key adSlot(String placementName) => Key('ads.slot.$placementName');
  static const settingsPlayGames = Key('settings.playGames');
  static const settingsVolume = Key('settings.volume');
  static const settingsAmbience = Key('settings.ambience');
  static const settingsVoice = Key('settings.voice');
  static const settingsHand = Key('settings.hand');
  static const settingsTips = Key('settings.tips');
  static const settingsShareApp = Key('settings.shareApp');

  // More games
  static const homeMoreGames = Key('home.moreGames');
  static const settingsMoreGames = Key('settings.moreGames');
  static const moreGamesScreen = Key('moreGames.screen');
  static const moreGamesBack = Key('moreGames.back');
  static Key moreGamesCard(String id) => Key('moreGames.card.$id');
  static Key moreGamesGet(String id) => Key('moreGames.get.$id');

  // Quick quiz (minigame framework)
  static const quizScreen = Key('quiz.screen');
  static const quizPrompt = Key('quiz.prompt');
  static const quizProgress = Key('quiz.progress');
  static const quizCheck = Key('quiz.check');
  static const quizNext = Key('quiz.next');
  static const quizExit = Key('quiz.exit');
  static const quizFeedback = Key('quiz.feedback');
  static const quizExplanation = Key('quiz.explanation');
  static const quizStars = Key('quiz.stars');
  static const quizSummary = Key('quiz.summary');
  static Key quizOption(int i) => Key('quiz.option.$i');

  // Shared minigames (door runner, balloon pop); [g] is the game id.
  static Key mgScreen(String g) => Key('$g.screen');
  static Key mgStart(String g) => Key('$g.start');
  static Key mgPrompt(String g) => Key('$g.prompt');
  static Key mgTimer(String g) => Key('$g.timer');
  static Key mgField(String g) => Key('$g.field');
  // Tug-of-war and flash review.
  static Key mgRope(String g) => Key('$g.rope');
  static Key mgFlip(String g) => Key('$g.flip');
  static Key mgKnew(String g) => Key('$g.knew');
  // Family Tug of war (two players, pass the device).
  static const familyStart = Key('family.start');
  static const familySetup = Key('family.setup');
  static Key familyPartner(String childId) => Key('family.partner.$childId');
  static Key familySubject(String subject) => Key('family.subject.$subject');
  static const familyBegin = Key('family.begin');
  static const familyPass = Key('family.pass');
  static const familyReady = Key('family.ready');
  static const familyTurn = Key('family.turn');
  static const familyFeedback = Key('family.feedback');
  static const familyNext = Key('family.next');
  static const familyResult = Key('family.result');
  static const familyDone = Key('family.done');
  static const familyExit = Key('family.exit');
  static Key familyChoice(int i) => Key('family.choice.$i');

  // Minigame menu
  static Key miniGameCard(String id) => Key('minigame.card.$id');
  static Key miniGameUnlock(String id) => Key('minigame.unlock.$id');

  // Tips: one dialog on the home page, never in a game
  static const tipHome = Key('tip.home');
  static const tipClose = Key('tip.close');
  static const tipDontShow = Key('tip.dontShow');

  // Design system kit (lib/ui/kit/). Every shared widget takes an `id` and keys itself
  // `ds.<kind>.<id>`; use these builders in tests.
  static Key dsButton(String id) => Key('ds.button.$id');
  static Key dsCoinChip(String id) => Key('ds.coinChip.$id');
  static Key dsStatChip(String id) => Key('ds.statChip.$id');
  static Key dsTopBar(String id) => Key('ds.topBar.$id');
  static Key dsBottomBar(String id) => Key('ds.bottomBar.$id');
  static Key dsTab(String barId, String tabId) => Key('ds.tab.$barId.$tabId');
  static Key dsCard(String id) => Key('ds.card.$id');
  static Key dsProgress(String id) => Key('ds.progress.$id');
  static Key dsMasteryChip(String id) => Key('ds.masteryChip.$id');
  static Key dsGameTile(String id) => Key('ds.gameTile.$id');
  static Key dsTopicCard(String id) => Key('ds.topicCard.$id');
  static Key gameArt(String id) => Key('art.game.$id');
  static Key avatarArt(String id) => Key('art.avatar.$id');
  static Key dsPackCard(String id) => Key('ds.packCard.$id');
  static Key dsSuggestedCard(String id) => Key('ds.suggestedCard.$id');
  static Key dsHero(String id) => Key('ds.hero.$id');
  static Key dsDialog(String id) => Key('ds.dialog.$id');
  static Key dsDialogAction(String id, String action) =>
      Key('ds.dialog.$id.$action');

  // Mode system and app shell (issue 2B1)
  static const modeToggle = Key('mode.toggle');
  static const modeGame = Key('mode.game');
  static const modeStudy = Key('mode.study');
  static const modeLock = Key('mode.lock');
  static const shell = Key('shell.screen');
  static const shellBottomBar =
      'shell'; // id of the bottom bar: `dsTab('shell', tabId)`
  static const playTab = Key('tab.play');
  static const challengesTab = Key('tab.challenges');
  static const shopTab = Key('tab.shop');
  static const learnTab = Key('tab.learn');
  static const progressTab = Key('tab.progress');
  static const reviseTab = Key('tab.revise');
  static const learnGoal = Key('learn.goal');

  // Study mode "Map" page: the topic path, nodes by topic key, the tap sheet
  static const mapEntry = Key('learn.mapEntry');
  static const mapScreen = Key('map.screen');
  static const mapTab = Key('tab.map');
  static const mapPath = Key('map.path');
  static Key mapSubject(String subject) => Key('map.subject.$subject');
  static Key mapYear(int year) => Key('map.year.$year');
  static Key mapNode(String key) => Key('map.node.$key');
  static Key mapPips(String key) => Key('map.pips.$key');
  static Key mapRevise(String key) => Key('map.revise.$key');
  static const mapSheet = Key('map.sheet');
  static const mapSheetClosed = Key('map.sheet.closed');
  static const mapEmpty = Key('map.empty');
  static Key progressTopic(String key) => Key('progress.topic.$key');
  static Key reviseTopic(String key) => Key('revise.topic.$key');
  // Practise my mistakes (Home entry in both modes, the round, the empty state)
  static const mistakesEntry = Key('mistakes.entry');
  static const mistakesRound = Key('mistakes.round');
  static const mistakesEmpty = Key('mistakes.empty');

  /// Parent area switch "Spaced review" (due items in Today's review).
  static const parentSpacedReview = Key('parent.spacedReview');
  static const playTryNext = Key('play.tryNext');
  static const playDaily = Key('play.daily');
  static const playHero = Key('play.hero');
  static Key playGame(String id) => Key('play.game.$id');
  static Key challengeClaim(String id) => Key('challenge.claim.$id');
  static Key challengeGoal(String id) => Key('challenge.goal.$id');

  /// Learning challenges on the Challenges tab: `newQuestions`, `newTopic`, `revise`.
  static Key learnChallenge(String id) => Key('challenge.learn.$id');
  static Key shopAvatar(String id) => Key('shop.avatar.$id');
  static Key shopTheme(String id) => Key('shop.theme.$id');
  static Key shopGame(String id) => Key('shop.game.$id');
  static const shopParentArea = Key('shop.parentArea');

  // Theme gallery (debug only)
  static const themeGallery = Key('gallery.theme');
  static const settingsThemeGallery = Key('settings.themeGallery');
  static Key galleryMode(String mode) => Key('gallery.mode.$mode');
  static const galleryLargeText = Key('gallery.largeText');
  static const galleryReduceMotion = Key('gallery.reduceMotion');
  // Settings (sound, music, reduce motion, text size, reminders, switch player, policy, version)
  static const shellSettings = Key('shell.settings');
  static const settingsReduceMotion = Key('settings.reduceMotion');
  static Key settingsTextSize(String name) => Key('settings.textSize.$name');
  static const settingsReminderTime = Key('settings.reminderTime');
  static const settingsSwitchPlayer = Key('settings.switchPlayer');
  static const settingsPrivacyPolicy = Key('settings.privacyPolicy');
  static const settingsVersion = Key('settings.version');
  static const settingsWebSaveNote = Key('settings.webSaveNote');
  static const settingsGetAndroidApp = Key('settings.getAndroidApp');
  static const settingsGrownUps = Key('settings.grownUps');
  static const settingsProgress = Key('settings.progress');

  // Progress and the grown-ups' area
  static const progressScreen = Key('progress.screen');
  static const reportPlayTime = Key('report.playTime');
  static const reportThisWeek = Key('report.thisWeek');
  static const reportLastWeek = Key('report.lastWeek');
  static const reportStrongest = Key('report.strongest');
  static const reportAttention = Key('report.attention');
  static Key reportPractise(String key) => Key('report.practise.$key');
  static const reportShare = Key('report.share');
  static const reportShareName = Key('report.shareName');
  static const reportTopicsCount = Key('report.topicsCount');
  static Key reportTopic(String key) => Key('report.topic.$key');
  static const parentReset = Key('parent.reset');
  static const parentResetConfirm = Key('parent.reset.confirm');

  /// Exam practice (C7).
  static const examEntry = Key('exam.entry');
  static const examSetupScreen = Key('exam.setup');
  static Key examSubject(String subject) => Key('exam.setup.subject.$subject');
  static const examTopic = Key('exam.setup.topic');
  static Key examTopicOption(String? topic) =>
      Key('exam.setup.topic.${topic ?? 'mixed'}');
  static Key examCount(int n) => Key('exam.setup.count.$n');
  static Key examMinutes(int? minutes) =>
      Key('exam.setup.minutes.${minutes ?? 'none'}');
  static const examStart = Key('exam.setup.start');
  static const examNotEnough = Key('exam.setup.notEnough');
  static const examPractiseLink = Key('exam.setup.practiseLink');
  static const examScreen = Key('exam.screen');
  static const examTimer = Key('exam.timer');
  static const examProgress = Key('exam.progress');
  static const examPrompt = Key('exam.prompt');
  static Key examOption(int i) => Key('exam.option.$i');
  static const examNumericField = Key('exam.numeric');
  static const examPrev = Key('exam.prev');
  static const examNext = Key('exam.next');
  static const examFlag = Key('exam.flag');
  static const examSubmit = Key('exam.submit');
  static const examSubmitConfirm = Key('exam.submit.confirm');
  static const examSubmitKeep = Key('exam.submit.keep');
  static const examSubmitUnanswered = Key('exam.submit.unanswered');
  static const examExit = Key('exam.exit');
  static const examExitConfirm = Key('exam.exit.confirm');
  static Key examGridCell(int i) => Key('exam.grid.$i');
  static const examResults = Key('exam.results');
  static const examScore = Key('exam.results.score');
  static const examTime = Key('exam.results.time');
  static const examTimedOut = Key('exam.results.timedOut');
  static Key examTopicRow(String key) => Key('exam.results.topic.$key');
  static Key examReviewItem(int i) => Key('exam.review.$i');
  static Key examReviewYours(int i) => Key('exam.review.$i.yours');
  static Key examReviewCorrect(int i) => Key('exam.review.$i.correct');
  static Key examReviewExplanation(int i) => Key('exam.review.$i.explanation');
  static Key examPractiseTopic(String key) => Key('exam.results.practise.$key');
  static const examDone = Key('exam.results.done');
  static const examHistory = Key('exam.history');
  static const examHistoryTrend = Key('exam.history.trend');
  static Key examHistoryRow(int i) => Key('exam.history.$i');
  static const parentExtraTime = Key('parent.extraTime.section');
  static Key parentExtraTimeOption(String name) =>
      Key('parent.extraTime.$name');

  // How-to-play dialog and Rules button (R1a)
  static const rulesDialog = Key('rules.dialog');
  static const rulesGotIt = Key('rules.gotIt');
  static const rulesButton = Key('rules.button');
  static Key rulesFor(String gameId) => Key('rules.$gameId');

  // The skill trail (T5): the screen, the Continue button, a rung, its stars and its sheet.
  static const trailEntry = Key('learn.trailEntry');
  static const trailScreen = Key('trail.screen');
  static const trailEmpty = Key('trail.empty');
  static const trailContinue = Key('trail.continue');
  static const trailSheet = Key('trail.sheet');
  static const trailPractise = Key('trail.sheet.practise');
  static const trailSkip = Key('trail.sheet.skip');
  static const trailCheckResult = Key('trail.check.result');
  static Key trailSubject(String s) => Key('trail.subject.$s');
  static Key trailNode(String key) => Key('trail.node.$key');
  static Key trailStars(String key) => Key('trail.stars.$key');
  static Key trailGame(String id) => Key('trail.game.$id');
}
