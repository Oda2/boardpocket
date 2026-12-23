import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';

class ChallengeProvider extends ChangeNotifier {
  final List<Challenge> _challenges = defaultChallenges;
  Challenge? _currentChallenge;

  List<Challenge> get challenges => _challenges;
  Challenge? get currentChallenge => _currentChallenge;

  final Random _random = Random();

  void shuffleChallenge() {
    if (_challenges.isEmpty) return;
    if (_challenges.length == 1) {
      _currentChallenge = _challenges.first;
    } else {
      Challenge next;
      do {
        next = _challenges[_random.nextInt(_challenges.length)];
      } while (next.id == _currentChallenge?.id);
      _currentChallenge = next;
    }
    notifyListeners();
  }

  void setChallenge(Challenge challenge) {
    _currentChallenge = challenge;
    notifyListeners();
  }
}
