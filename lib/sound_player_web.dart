import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'game_sound.dart';

GameSoundPlayer createGameSoundPlayer() => _WebAudioGameSoundPlayer();

class _WebAudioGameSoundPlayer implements GameSoundPlayer {
  web.AudioContext? _context;
  late final _samples = {
    GameSound.move: web.HTMLAudioElement()
      ..src = Uri.base.resolve('assets/sklad/peremechenie.wav').toString()
      ..preload = 'auto'
      ..volume = 0.6,
    GameSound.capture: web.HTMLAudioElement()
      ..src = Uri.base.resolve('assets/sklad/perevorot.wav').toString()
      ..preload = 'auto'
      ..volume = 0.6,
  };

  _WebAudioGameSoundPlayer() {
    for (final sample in _samples.values) {
      sample.load();
    }
  }

  @override
  void play(GameSound sound) {
    if (sound == GameSound.move || sound == GameSound.capture) {
      _playSample(sound);
      return;
    }

    final context = _context ??= web.AudioContext();
    if (context.state == 'suspended') {
      context.resume();
    }

    final startAt = context.currentTime;
    switch (sound) {
      case GameSound.diceRoll:
        _playDiceRoll(context, startAt);
      case GameSound.shardSelect:
        _tone(
          context,
          startAt: startAt,
          startFrequency: 760,
          endFrequency: 610,
          duration: 0.055,
          volume: 0.022,
          waveform: 'triangle',
        );
      case GameSound.move:
      case GameSound.capture:
        break;
      case GameSound.reservePlacement:
        _tone(
          context,
          startAt: startAt,
          startFrequency: 720,
          endFrequency: 940,
          duration: 0.13,
          volume: 0.019,
        );
        _tone(
          context,
          startAt: startAt + 0.075,
          startFrequency: 940,
          endFrequency: 1220,
          duration: 0.14,
          volume: 0.015,
        );
      case GameSound.victory:
        for (final (index, frequency) in [
          523.25,
          659.25,
          783.99,
          1046.5,
        ].indexed) {
          _tone(
            context,
            startAt: startAt + index * 0.17,
            startFrequency: frequency,
            endFrequency: frequency * 1.005,
            duration: 0.31,
            volume: 0.022,
          );
        }
    }
  }

  void _playDiceRoll(web.AudioContext context, double startAt) {
    final duration =
        diceRollDuration.inMicroseconds / Duration.microsecondsPerSecond;
    final sampleRate = context.sampleRate;
    final frameCount = (sampleRate * duration).round();
    final buffer = context.createBuffer(1, frameCount, sampleRate);
    final samples = buffer.getChannelData(0).toDart;
    final random = math.Random();
    var nextImpact = random.nextDouble() * 0.025;
    var previousImpact = 0.0;
    var impactLevel = 0.0;

    for (var frame = 0; frame < frameCount; frame++) {
      final time = frame / sampleRate;
      if (time >= nextImpact) {
        previousImpact = time;
        impactLevel = 0.25 + random.nextDouble() * 0.75;
        nextImpact =
            time + 0.04 + time / duration * 0.055 + random.nextDouble() * 0.02;
      }

      final decay = math.exp(-(time - previousImpact) * 55);
      final fade = math.pow(1 - time / duration, 1.3).toDouble();
      samples[frame] =
          (random.nextDouble() * 2 - 1) * impactLevel * decay * fade * 0.45;
    }

    final source = context.createBufferSource()..buffer = buffer;
    final filter = context.createBiquadFilter()
      ..type = 'lowpass'
      ..frequency.setValueAtTime(2400, startAt)
      ..Q.setValueAtTime(0.7, startAt);
    final envelope = context.createGain()
      ..gain.setValueAtTime(0.32, startAt)
      ..gain.exponentialRampToValueAtTime(0.0001, startAt + duration);

    source.connect(filter);
    filter.connect(envelope);
    envelope.connect(context.destination);
    source
      ..start(startAt)
      ..stop(startAt + duration);
  }

  void _playSample(GameSound sound) {
    final sample = _samples[sound]!;
    sample
      ..pause()
      ..currentTime = 0;
    unawaited(
      sample.play().toDart.then<void>((_) {}).catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'game audio',
            context: ErrorDescription('while playing $sound'),
          ),
        );
      }),
    );
  }

  void _tone(
    web.AudioContext context, {
    required double startAt,
    required double startFrequency,
    required double endFrequency,
    required double duration,
    required double volume,
    String waveform = 'sine',
  }) {
    final oscillator = context.createOscillator()..type = waveform;
    final envelope = context.createGain();
    final endAt = startAt + duration;

    oscillator.frequency
      ..setValueAtTime(startFrequency, startAt)
      ..exponentialRampToValueAtTime(endFrequency, endAt);
    envelope.gain
      ..setValueAtTime(0.0001, startAt)
      ..linearRampToValueAtTime(volume, startAt + 0.012)
      ..exponentialRampToValueAtTime(0.0001, endAt);

    oscillator
      ..connect(envelope)
      ..start(startAt)
      ..stop(endAt + 0.01);
    envelope.connect(context.destination);
  }

  @override
  void dispose() {
    for (final sample in _samples.values) {
      sample.pause();
    }
    final context = _context;
    _context = null;
    if (context != null && context.state != 'closed') {
      unawaited(context.close().toDart);
    }
  }
}
