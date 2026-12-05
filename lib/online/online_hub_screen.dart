import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_theme.dart';
import '../logic/game.dart';
import 'online_game_screen.dart';
import 'online_service.dart';

class OnlineHubScreen extends StatefulWidget {
  const OnlineHubScreen({super.key});

  @override
  State<OnlineHubScreen> createState() => _OnlineHubScreenState();
}

class _OnlineHubScreenState extends State<OnlineHubScreen> {
  late final OnlineService _service;
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _leaderboardFuture;
  Map<String, dynamic>? _profile;
  bool _busy = false;
  bool _emailMode = false;
  bool _registerMode = false;
  String? _error;
  String? _notice;
  int _turnDuration = 60;

  @override
  void initState() {
    super.initState();
    _service = OnlineService(Supabase.instance.client);
    _leaderboardFuture = _service.getLeaderboard();
    if (_service.currentUser != null) {
      _loadProfile();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _service.getProfile();
      if (mounted) {
        setState(() {
          _profile = profile;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Не удалось загрузить профиль: $error';
        });
      }
    }
  }

  Future<void> _runAuth(Future<AuthResponse> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final response = await action();
      if (response.session == null && response.user != null) {
        setState(() {
          _notice = 'Проверьте почту и подтвердите регистрацию.';
        });
      } else {
        await _loadProfile();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Не удалось войти: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _signInAsGuest() async {
    if (!_validateUsername()) return;
    await _runAuth(() => _service.signInAsGuest(_usernameController.text));
  }

  Future<void> _signUp() async {
    if (!_validateUsername()) return;
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() => _error = 'Введите email и пароль.');
      return;
    }
    await _runAuth(
      () => _service.signUp(
        username: _usernameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );
  }

  Future<void> _signIn() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() => _error = 'Введите email и пароль.');
      return;
    }
    await _runAuth(
      () => _service.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );
  }

  bool _validateUsername() {
    final username = _usernameController.text.trim();
    if (!RegExp(r'^[\p{L}\p{N}_-]{3,20}$', unicode: true)
        .hasMatch(username)) {
      setState(
        () => _error =
            'Никнейм должен содержать 3–20 букв, цифр, _ или -.',
      );
      return false;
    }
    return true;
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _service.signOut();
      setState(() {
        _profile = null;
        _error = null;
        _notice = null;
      });
    } catch (error) {
      setState(() => _error = 'Не удалось выйти: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createRoom() async {
    await _runRoomAction(() async {
      final room = await _service.createGame(
        turnDurationSeconds: _turnDuration,
        initialGame: GameState.newGame(),
      );
      await _openRoom(room);
    });
  }

  Future<void> _findRandomOpponent() async {
    await _runRoomAction(() async {
      final room = await _service.findOrCreateMatch(
        turnDurationSeconds: _turnDuration,
        initialGame: GameState.newGame(),
      );
      if (!mounted) return;
      final status = room['status'];
      if (status == 'playing') {
        await _openRoom(room);
      } else if (status == 'waiting') {
        final matchedRoom = await Navigator.of(context)
            .push<Map<String, dynamic>>(
              MaterialPageRoute(
                builder: (_) =>
                    _MatchmakingScreen(service: _service, initialRoom: room),
              ),
            );
        if (matchedRoom != null && mounted) await _openRoom(matchedRoom);
      } else {
        throw StateError('Matchmaking returned an unexpected status: $status');
      }
    });
  }

  Future<void> _joinRoom() async {
    if (_codeController.text.trim().length != 4) {
      setState(() => _error = 'Введите четырёхзначный код комнаты.');
      return;
    }
    await _runRoomAction(() async {
      final room = await _service.joinGame(_codeController.text);
      await _openRoom(room);
    });
  }

  Future<void> _runRoomAction(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Не удалось открыть комнату: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRoom(Map<String, dynamic> room) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnlineGameScreen(
          service: _service,
          initialRoom: room,
          localProfile: _profile!,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _leaderboardFuture = _service.getLeaderboard();
      });
      await _loadProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('Игра по сети')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_profile == null) ..._buildAuthPanel(),
                  if (_profile != null) ..._buildLobbyPanel(),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    _MessageBox(text: _error!, isError: true),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 12),
                    _MessageBox(text: _notice!, isError: false),
                  ],
                  const SizedBox(height: 18),
                  _buildLeaderboard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAuthPanel() => [
    _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _registerMode ? 'Регистрация' : 'Вход в аккаунт',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (!_emailMode || _registerMode)
            TextField(
              key: const Key('online-username'),
              controller: _usernameController,
              maxLength: 20,
              decoration: const InputDecoration(
                labelText: 'Никнейм',
                helperText: '3–20 символов: буквы, цифры, _ или -',
              ),
            ),
          if (_emailMode || _registerMode) ...[
            TextField(
              key: const Key('online-email'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              key: const Key('online-password'),
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Пароль'),
            ),
          ],
          const SizedBox(height: 10),
          if (_registerMode)
            FilledButton(
              key: const Key('online-register'),
              onPressed: _busy ? null : _signUp,
              child: const Text('Зарегистрироваться'),
            )
          else ...[
            if (!_emailMode) ...[
              FilledButton(
                key: const Key('online-guest'),
                onPressed: _busy ? null : _signInAsGuest,
                child: const Text('Играть как гость'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('online-email-login'),
                onPressed: _busy
                    ? null
                    : () => setState(() => _emailMode = true),
                child: const Text('Войти или зарегистрироваться по Email'),
              ),
            ] else ...[
              FilledButton(
                key: const Key('online-login'),
                onPressed: _busy ? null : _signIn,
                child: const Text('Войти'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _emailMode = true;
                        _registerMode = true;
                      }),
                child: const Text('Создать аккаунт'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _emailMode = false;
                        _registerMode = false;
                      }),
                child: const Text('Вернуться к гостевой игре'),
              ),
            ],
          ],
          if (_registerMode)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _registerMode = false),
              child: const Text('Назад ко входу'),
            ),
          if (_busy) ...[
            const SizedBox(height: 10),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    ),
  ];

  List<Widget> _buildLobbyPanel() => [
    _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _profile!['username'] as String,
                  key: const Key('online-profile-username'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _signOut,
                child: const Text('Выйти'),
              ),
            ],
          ),
          Text(
            'Elo ${_profile!['elo_rating']} · '
            'Победы ${_profile!['wins']} · Поражения ${_profile!['losses']}',
            key: const Key('online-profile-rating'),
          ),
          const Divider(height: 28),
          Text('Быстрая игра', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: const Key('online-turn-duration'),
            initialValue: _turnDuration,
            decoration: const InputDecoration(labelText: 'Время на ход'),
            items: const [30, 60, 90]
                .map(
                  (seconds) => DropdownMenuItem(
                    value: seconds,
                    child: Text('$seconds секунд'),
                  ),
                )
                .toList(),
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _turnDuration = value);
                  },
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('online-find-match'),
            onPressed: _busy ? null : _findRandomOpponent,
            icon: const Icon(Icons.bolt),
            label: const Text('Найти случайного соперника'),
          ),
          const Divider(height: 28),
          Text('Игра с другом', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('online-create-room'),
            onPressed: _busy ? null : _createRoom,
            icon: const Icon(Icons.add),
            label: const Text('Создать комнату'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('online-room-code'),
            controller: _codeController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(
              labelText: 'Код комнаты',
              hintText: 'Например, 0427',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('online-join-room'),
            onPressed: _busy ? null : _joinRoom,
            child: const Text('Войти по коду'),
          ),
          if (_busy) ...[
            const SizedBox(height: 10),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    ),
  ];

  Widget _buildLeaderboard() => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Таблица лидеров · Топ-20',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _leaderboardFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Не удалось загрузить рейтинг: ${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final profiles = snapshot.data!;
            if (profiles.isEmpty) return const Text('Пока нет игроков.');
            return Column(
              children: [
                for (var index = 0; index < profiles.length; index++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Text('${index + 1}.'),
                    title: Text(profiles[index]['username'] as String),
                    subtitle: Text(
                      '${profiles[index]['wins']} побед · '
                      '${profiles[index]['losses']} поражений',
                    ),
                    trailing: Text('${profiles[index]['elo_rating']} Elo'),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _MatchmakingScreen extends StatefulWidget {
  const _MatchmakingScreen({required this.service, required this.initialRoom});

  final OnlineService service;
  final Map<String, dynamic> initialRoom;

  @override
  State<_MatchmakingScreen> createState() => _MatchmakingScreenState();
}

class _MatchmakingScreenState extends State<_MatchmakingScreen> {
  late final StreamSubscription<Map<String, dynamic>> _roomSubscription;
  bool _cancelling = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final gameId = widget.initialRoom['id'] as String;
    _roomSubscription = widget.service
        .watchGame(gameId)
        .listen(
          _onRoomUpdate,
          onError: (Object error, StackTrace stackTrace) {
            if (mounted) {
              setState(() => _error = 'Не удалось следить за поиском: $error');
            }
          },
        );
  }

  @override
  void dispose() {
    unawaited(_roomSubscription.cancel());
    super.dispose();
  }

  void _onRoomUpdate(Map<String, dynamic> room) {
    if (room['status'] == 'playing' && mounted) {
      Navigator.of(context).pop(room);
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _cancelling = true;
      _error = null;
    });
    try {
      await widget.service.cancelMatchmaking(
        widget.initialRoom['id'] as String,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _cancelling = false;
          _error = 'Не удалось отменить поиск: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      appBar: AppBar(title: const Text('Поиск соперника')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 22),
                Text(
                  'Ищем случайного соперника...',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Время на ход: ${widget.initialRoom['turn_duration_sec']} сек.',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                OutlinedButton(
                  key: const Key('online-cancel-matchmaking'),
                  onPressed: _cancelling ? null : _cancel,
                  child: _cancelling
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Отмена'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.text, required this.isError});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: isError ? AppColors.error : AppColors.accent),
    ),
    child: Text(
      text,
      style: TextStyle(color: isError ? AppColors.error : AppColors.accentText),
    ),
  );
}
