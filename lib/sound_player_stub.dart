import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'game_sound.dart';

GameSoundPlayer createGameSoundPlayer() => _NativeGameSoundPlayer();

class _NativeGameSoundPlayer implements GameSoundPlayer {
  static const _sampleRate = 22050;

  final Map<GameSound, AudioPlayer> _players = {
    for (final sound in GameSound.values) sound: AudioPlayer(),
  };

  final Map<GameSound, Source> _sources = {
    GameSound.diceRoll: AssetSource('sklad/kubik.wav'),
    GameSound.shardSelect: BytesSource(
      _createToneWav([(frequency: 760, duration: 0.055, gap: 0)]),
    ),
    GameSound.move: AssetSource('sklad/peremechenie.wav'),
    GameSound.capture: AssetSource('sklad/perevorot.wav'),
    GameSound.reservePlacement: BytesSource(
      _createToneWav([
        (frequency: 720, duration: 0.13, gap: 0.02),
        (frequency: 940, duration: 0.14, gap: 0),
      ]),
    ),
    GameSound.victory: BytesSource(
      _createToneWav([
        (frequency: 523.25, duration: 0.18, gap: 0.02),
        (frequency: 659.25, duration: 0.18, gap: 0.02),
        (frequency: 783.99, duration: 0.18, gap: 0.02),
        (frequency: 1046.5, duration: 0.31, gap: 0),
      ]),
    ),
  };

  @override
  void play(GameSound sound) {
    unawaited(_play(sound));
  }

  Future<void> _play(GameSound sound) async {
    try {
      final player = _players[sound]!;
      await player.stop();
      await player.play(
        _sources[sound]!,
        volume: sound == GameSound.move || sound == GameSound.capture
            ? 0.6
            : 0.35,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'game audio',
          context: ErrorDescription('while playing $sound'),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final player in _players.values) {
      unawaited(player.dispose());
    }
  }

  static Uint8List _createToneWav(
    List<({double frequency, double duration, double gap})> notes,
  ) {
    final frames = notes.fold<int>(
      0,
      (total, note) =>
          total +
          (_sampleRate * note.duration).round() +
          (_sampleRate * note.gap).round(),
    );
    final wav = ByteData(44 + frames * 2);
    final header = [
      0x52,
      0x49,
      0x46,
      0x46,
      ..._littleEndian32(36 + frames * 2),
      0x57,
      0x41,
      0x56,
      0x45,
      0x66,
      0x6d,
      0x74,
      0x20,
      ..._littleEndian32(16),
      1,
      0,
      1,
      0,
      ..._littleEndian32(_sampleRate),
      ..._littleEndian32(_sampleRate * 2),
      2,
      0,
      16,
      0,
      0x64,
      0x61,
      0x74,
      0x61,
      ..._littleEndian32(frames * 2),
    ];
    for (var index = 0; index < header.length; index++) {
      wav.setUint8(index, header[index]);
    }

    var frame = 0;
    for (final note in notes) {
      final noteFrames = (_sampleRate * note.duration).round();
      for (var index = 0; index < noteFrames; index++, frame++) {
        final time = index / _sampleRate;
        final attack = (time / 0.008).clamp(0.0, 1.0);
        final release = ((note.duration - time) / 0.035).clamp(0.0, 1.0);
        final envelope = math.min(attack, release);
        final sample =
            math.sin(2 * math.pi * note.frequency * time) * envelope * 0.55;
        wav.setInt16(44 + frame * 2, (sample * 32767).round(), Endian.little);
      }
      frame += (_sampleRate * note.gap).round();
    }
    return wav.buffer.asUint8List();
  }

  static List<int> _littleEndian32(int value) => [
    value & 0xff,
    (value >> 8) & 0xff,
    (value >> 16) & 0xff,
    (value >> 24) & 0xff,
  ];
}
