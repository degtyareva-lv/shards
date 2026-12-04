import 'game_sound.dart';

GameSoundPlayer createGameSoundPlayer() => _SilentGameSoundPlayer();

class _SilentGameSoundPlayer implements GameSoundPlayer {
  @override
  void play(GameSound sound) {}

  @override
  void dispose() {}
}
