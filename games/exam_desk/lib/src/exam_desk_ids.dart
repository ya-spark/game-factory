import 'package:flutter/widgets.dart';

/// The stable test IDs of Exam desk (hard rule 4). The key strings are part of the game's contract: tests in
/// every container use them. The shared ones (screen, intro, start, exit, prompt, results, done, banner,
/// speak) are the `GameIds.mg*` keys with the game id `exam_desk`.
abstract final class ExamDeskIds {
  static const screen = Key('exam_desk.screen');
  static const intro = Key('exam_desk.intro');
  static const start = Key('exam_desk.start');
  static const exit = Key('exam_desk.exit');
  static const exitDialog = Key('exam_desk.exit.dialog');
  static const exitConfirm = Key('exam_desk.exit.confirm');
  static const exitCancel = Key('exam_desk.exit.cancel');
  static const banner = Key('exam_desk.banner');

  // top bar
  static const topBar = Key('exam_desk.top_bar');
  static const zoom = Key('exam_desk.zoom');
  static const timer = Key('exam_desk.timer');
  static const hideTime = Key('exam_desk.hide_time');
  static const progress = Key('exam_desk.progress');
  static const navigator = Key('exam_desk.navigator');
  static const speak = Key('exam_desk.speak');
  static const calculator = Key('exam_desk.calculator');
  static const more = Key('exam_desk.more');
  static const moreZoom = Key('exam_desk.more.zoom');
  static const moreSpeak = Key('exam_desk.more.speak');

  // question
  static const body = Key('exam_desk.body');
  static const prompt = Key('exam_desk.prompt');
  static const figure = Key('exam_desk.figure');
  static const figureDialog = Key('exam_desk.figure.dialog');
  static const figureClose = Key('exam_desk.figure.close');
  static Key option(int i) => Key('exam_desk.option.$i');
  static const twoNote = Key('exam_desk.two_note');
  static const numericField = Key('exam_desk.numeric');
  static Key clozeGap(String gap) => Key('exam_desk.cloze.$gap');
  static Key clozeChoice(String gap, int i) =>
      Key('exam_desk.cloze.$gap.choice.$i');
  static Key categoryCell(int row, int col) =>
      Key('exam_desk.category.$row.$col');
  static Key seriesCard(int step) => Key('exam_desk.series.card.$step');
  static Key seriesSlot(int slot) => Key('exam_desk.series.slot.$slot');
  static Key pairLeft(int i) => Key('exam_desk.pair.left.$i');
  static Key pairRight(int i) => Key('exam_desk.pair.right.$i');

  // bottom bar
  static const bottomBar = Key('exam_desk.bottom_bar');
  static const back = Key('exam_desk.back');
  static const flag = Key('exam_desk.flag');
  static const next = Key('exam_desk.next');

  // dialogs
  static const navigatorDialog = Key('exam_desk.navigator.dialog');
  static const navigatorClose = Key('exam_desk.navigator.close');
  static Key navTile(int i) => Key('exam_desk.navigator.tile.$i');
  // Practice and Revise: Submit, the feedback under the answers, and the endless run's "N of last 10"
  static const submit = Key('exam_desk.submit');
  static const feedback = Key('exam_desk.feedback');
  static const feedbackTitle = Key('exam_desk.feedback.title');
  static const lastTen = Key('exam_desk.last_ten');

  // calculator
  static const calcPanel = Key('exam_desk.calc');
  static const calcDisplay = Key('exam_desk.calc.display');
  static const calcClose = Key('exam_desk.calc.close');
  static Key calcKey(String k) => Key('exam_desk.calc.key.$k');

  // end page
  static const endPage = Key('exam_desk.end');
  static Key endFilter(String name) => Key('exam_desk.end.filter.$name');
  static Key endTile(int i) => Key('exam_desk.end.tile.$i');
  static const endBack = Key('exam_desk.end.back');
  static const finish = Key('exam_desk.finish');
  static const finishDialog = Key('exam_desk.finish.dialog');
  static const finishConfirm = Key('exam_desk.finish.confirm');
  static const finishCancel = Key('exam_desk.finish.cancel');

  // results and review
  static const results = Key('exam_desk.results');
  static const timeUpNote = Key('exam_desk.results.time_up');
  static const score = Key('exam_desk.score');
  static const reviewOpen = Key('exam_desk.review.open');
  static const review = Key('exam_desk.review');
  static Key reviewItem(int i) => Key('exam_desk.review.item.$i');
  static const reviewBack = Key('exam_desk.review.back');
  static const done = Key('exam_desk.done');
}
