import 'game_sound.dart';
import 'sound_player_stub.dart'
    if (dart.library.js_interop) 'sound_player_web.dart' as platform;

export 'game_sound.dart';

GameSoundPlayer createDefaultGameSoundPlayer() =>
    platform.createGameSoundPlayer();
