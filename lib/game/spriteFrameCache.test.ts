import test from 'node:test';
import assert from 'node:assert/strict';
import { SpriteFrameCache } from './spriteFrameCache';

test('sprite cache retains pose metadata with its surface and evicts the least recently used frame by bytes', () => {
  const cache = new SpriteFrameCache<string>(64);
  const frame = { width: 2, height: 4 };
  cache.set('idle:1', 'idle pose', frame);
  cache.set('attack:1', 'attack pose', frame);
  assert.equal(cache.get('idle:1'), 'idle pose');
  cache.set('attack:2', 'second attack pose', frame);
  assert.equal(cache.get('attack:1'), undefined);
  assert.equal(cache.get('idle:1'), 'idle pose');
  assert.equal(cache.retainedBytes, 64);

  cache.deletePrefix('attack:');
  assert.equal(cache.retainedBytes, 32);
  cache.set('idle:1', 'new idle pose', { width: 3, height: 4 });
  assert.equal(cache.retainedBytes, 48);
  assert.equal(cache.get('idle:1'), 'new idle pose');

  cache.set('huge', 'oversized pose', { width: 8, height: 8 });
  assert.equal(cache.get('huge'), undefined);
  assert.equal(cache.retainedBytes, 48);
  cache.clear();
  assert.equal(cache.retainedBytes, 0);
});
