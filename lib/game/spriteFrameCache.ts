const MEBIBYTE = 1024 * 1024;

export const SPRITE_FRAME_BUDGET = {
  rudra: 48 * MEBIBYTE,
  enemies: 32 * MEBIBYTE,
  bosses: 32 * MEBIBYTE,
};

/** Bounds the retained RGBA frame surfaces and refreshes frequently used poses. */
export class SpriteFrameCache<T> {
  private readonly entries = new Map<string, { value: T; bytes: number }>();
  private bytes = 0;

  constructor(private readonly budget: number) {}

  get retainedBytes(): number {
    return this.bytes;
  }

  get(key: string): T | undefined {
    const entry = this.entries.get(key);
    if (!entry) return undefined;
    this.entries.delete(key);
    this.entries.set(key, entry);
    return entry.value;
  }

  set(key: string, value: T, frame: Pick<HTMLCanvasElement, 'width' | 'height'>): void {
    this.delete(key);
    const bytes = frame.width * frame.height * 4;
    if (bytes > this.budget) return;
    while (this.bytes + bytes > this.budget) {
      const oldest = this.entries.keys().next();
      if (oldest.done) break;
      this.delete(oldest.value);
    }
    this.entries.set(key, { value, bytes });
    this.bytes += bytes;
  }

  deletePrefix(prefix: string): void {
    for (const key of this.entries.keys()) {
      if (key.startsWith(prefix)) this.delete(key);
    }
  }

  clear(): void {
    this.entries.clear();
    this.bytes = 0;
  }

  private delete(key: string): void {
    const entry = this.entries.get(key);
    if (!entry) return;
    this.entries.delete(key);
    this.bytes -= entry.bytes;
  }
}
