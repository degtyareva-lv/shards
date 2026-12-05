import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/game.dart';

class OnlineService {
  OnlineService(this.client);

  final SupabaseClient client;

  User? get currentUser => client.auth.currentUser;

  Future<AuthResponse> signInAsGuest(String username) =>
      client.auth.signInAnonymously(data: {'username': username.trim()});

  Future<AuthResponse> signUp({
    required String username,
    required String email,
    required String password,
  }) => client.auth.signUp(
    email: email.trim(),
    password: password,
    data: {'username': username.trim()},
  );

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) => client.auth.signInWithPassword(
    email: email.trim(),
    password: password,
  );

  Future<void> signOut() => client.auth.signOut();

  Future<Map<String, dynamic>> getProfile() async {
    final user = currentUser;
    if (user == null) {
      throw StateError('Sign in before loading your profile.');
    }
    return await client
        .from('profiles')
        .select('id, username, elo_rating, wins, losses')
        .eq('id', user.id)
        .single();
  }

  Future<Map<String, dynamic>> getProfileById(String playerId) async =>
      await client
          .from('profiles')
          .select('id, username, elo_rating, wins, losses')
          .eq('id', playerId)
          .single();

  Future<Map<String, dynamic>> updateUsername(String username) async =>
      await client.rpc(
            'update_my_username',
            params: {'p_username': username.trim()},
          )
          as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    final rows = await client
        .from('profiles')
        .select('id, username, elo_rating, wins, losses')
        .order('elo_rating', ascending: false)
        .order('wins', ascending: false)
        .limit(20);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> createGame({
    required int turnDurationSeconds,
    required GameState initialGame,
  }) async =>
      await client.rpc(
            'create_game',
            params: {
              'p_board_state': initialGame.toJson(),
              'p_turn_duration_sec': turnDurationSeconds,
            },
          )
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> findOrCreateMatch({
    required int turnDurationSeconds,
    required GameState initialGame,
  }) async =>
      await client.rpc(
            'find_or_create_match',
            params: {
              'p_board_state': initialGame.toJson(),
              'p_turn_duration_sec': turnDurationSeconds,
            },
          )
          as Map<String, dynamic>;

  Future<void> cancelMatchmaking(String gameId) async {
    await client.rpc(
      'cancel_matchmaking',
      params: {'p_game_id': gameId},
    );
  }

  Future<Map<String, dynamic>> joinGame(String code) async =>
      await client.rpc(
            'join_game',
            params: {'p_code': code.trim()},
          )
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> getGame(String gameId) async => await client
      .from('games')
      .select()
      .eq('id', gameId)
      .single();

  Stream<Map<String, dynamic>> watchGame(String gameId) => client
      .from('games')
      .stream(primaryKey: ['id'])
      .eq('id', gameId)
      .map((rows) {
        if (rows.isEmpty) {
          throw StateError('The online game is no longer available.');
        }
        return rows.first;
      });

  Future<void> submitGameState({
    required String gameId,
    required GameState game,
    required List<int> dice,
  }) async {
    final winner = game.winner;
    await client.rpc(
      'submit_game_state',
      params: {
        'p_game_id': gameId,
        'p_board_state': game.toJson(),
        'p_dice': dice,
        'p_next_turn': game.currentPlayer.name,
        'p_winner_id': winner == null ? null : currentUser!.id,
      },
    );
  }

  Future<void> claimTimeout({
    required String gameId,
    required String winnerId,
  }) async {
    await client.rpc(
      'finish_game_and_update_elo',
      params: {
        'p_game_id': gameId,
        'p_winner_id': winnerId,
        'p_reason': 'timeout',
      },
    );
  }
}
