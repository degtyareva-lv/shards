enum GameSound {
  diceRoll,
  shardSelect,
  move,
  capture,
  reservePlacement,
  victory,
}

const diceRollDuration = Duration(milliseconds: 780);

abstract interface class GameSoundPlayer {
  void play(GameSound sound);

  void dispose();
}
