import '../../services/budget_planner_service.dart';
import '../view_model.dart';

/// "Teach the AI": words students typed in the AI Budget Planner that no
/// product matched, most asked first, live.
class TeachAiViewModel extends ViewModel {
  TeachAiViewModel(this._planner) {
    follow(_planner.watchUnmatchedWords(), (list) => words = list);
  }

  final BudgetPlannerService _planner;

  /// Null while loading.
  List<WishWord>? words;

  bool get loading => words == null && error == null;

  /// Taught as a tag, or just noise: take it off the list.
  Future<void> dismiss(String word) => _planner.dismissWord(word);
}
