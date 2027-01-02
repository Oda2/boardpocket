import '../database/database_helper.dart';
import '../models/mesa_models.dart';

/// Scheduled matches, game loans, match photos and game exits
/// ("Já tive") — schema v18. Thin typed layer over [DatabaseHelper].
class MesaRepository {
  final DatabaseHelper _db;
  MesaRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  static int _sequence = 0;
  static String newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';

  // Scheduled matches
  Future<List<ScheduledMatch>> scheduledMatches() async => [
    for (final row in await _db.getScheduledMatches())
      ScheduledMatch.fromMap(row),
  ];

  Future<void> addScheduledMatch(ScheduledMatch match) =>
      _db.insertScheduledMatch(match.toMap());

  Future<void> updateScheduledMatch(ScheduledMatch match) =>
      _db.updateScheduledMatch(match.id, match.toMap());

  Future<void> deleteScheduledMatch(String id) => _db.deleteScheduledMatch(id);

  // Loans
  Future<List<GameLoan>> loans({String? gameId}) async => [
    for (final row in await _db.getGameLoans(gameId: gameId))
      GameLoan.fromMap(row),
  ];

  Future<List<GameLoan>> activeLoans() async =>
      (await loans()).where((loan) => loan.isActive).toList();

  Future<Set<String>> loanedGameIds() async => {
    for (final loan in await activeLoans()) loan.gameId,
  };

  Future<void> addLoan(GameLoan loan) => _db.insertGameLoan(loan.toMap());

  Future<void> returnLoan(GameLoan loan) => _db.updateGameLoan(
    loan.id,
    loan.copyWith(returnedAt: DateTime.now()).toMap(),
  );

  Future<void> deleteLoan(String id) => _db.deleteGameLoan(id);

  /// Corrects a loan record (borrower, dates, description).
  Future<void> updateLoan(GameLoan loan) =>
      _db.updateGameLoan(loan.id, loan.toMap());

  // Match photos (local files only)
  Future<List<MatchPhoto>> photos(String sessionId) async => [
    for (final row in await _db.getMatchPhotos(sessionId))
      MatchPhoto.fromMap(row),
  ];

  Future<void> addPhoto(MatchPhoto photo) =>
      _db.insertMatchPhoto(photo.toMap());

  Future<void> deletePhoto(String id) => _db.deleteMatchPhoto(id);

  // Game exits ("Já tive")
  Future<List<GameExit>> exits({String? gameId}) async => [
    for (final row in await _db.getGameExits(gameId: gameId))
      GameExit.fromMap(row),
  ];

  Future<void> addExit(GameExit exit) => _db.insertGameExit(exit.toMap());

  Future<void> markExitReturned(GameExit exit) => _db.updateGameExit(
    exit.id,
    exit.copyWith(returnedAt: DateTime.now()).toMap(),
  );

  /// Corrects an exit record (kind, date, amount, description).
  Future<void> updateExit(GameExit exit) =>
      _db.updateGameExit(exit.id, exit.toMap());

  Future<void> deleteExit(String id) => _db.deleteGameExit(id);
}
