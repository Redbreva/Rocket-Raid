// What the shared browser test (BBCGameKit/Web/test.mjs) needs to know about this game.
export default {
  // How far across the picture the ship must have moved, in the game's units.
  stepRight: 60, mouseRight: 100, stickRight: 60,
  // How far down the pointer is while the ship follows it: clear of the hills.
  mouseY: 300,
  // The engine is felt all the time.
  hums: { on: '' },
  // The command core, to shoot at.
  beforeFiring: 'webGame.game.test_set(1, 0)',
  // Before the ship is left to its fate: the core, until the score beats the lowest in the table, then crashes.
  goodScore: `(() => { const g = webGame.game;
    for (let i = 0; i < 36000 && g.test_state(4) !== 2; i++) {
      if (g.test_state(4) === 0) { g.game_key(122, 1, 0); webGame.step(1 / 60); g.game_key(122, 0, 0); }
      if (i % 30 === 0) { g.game_key(49, 0, 0); g.game_key(49, 1, 32); }
      if (i % 240 === 0 && g.test_state(4) === 1) g.test_set(g.test_state(0) < 6000 ? 1 : 2, 0);
      webGame.step(1 / 60);
    }
    g.game_key(49, 0, 0); })()`,
  // Every frame of the forty minutes: another sector every 20 seconds, bombs, and now and then the core.
  keepGoing: `if (g.test_state(4) === 1) {
    if (i % 1200 === 0) g.test_set(0, i / 1200);
    if (i % 8400 === 1100) g.test_set(1, 0);
    if (i % 60 === 0) { g.game_key(6, 0, 0); g.game_key(6, 1, 122); }
    soak.missions = Math.max(soak.missions ?? 0, g.test_state(8));
  }`,
};
