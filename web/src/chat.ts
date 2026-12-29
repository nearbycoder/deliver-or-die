// Optional audience votes. Off unless the player turns it on. Reads public chat anonymously:
// no account, no token, nothing is ever sent beyond joining the channel.
export class Votes {
  private ws: WebSocket | null = null; private seen = new Map<string, number>(); options: number[] = []; left = 0; state = 'off'; channel = '';
  connect(channel: string, url = 'wss://irc-ws.chat.twitch.tv:443') {
    this.close(); this.channel = channel.trim().toLowerCase().replace(/^#/, ''); if (!/^[a-z0-9_]{2,30}$/.test(this.channel)) { this.state = 'local'; return; } this.state = 'connecting'; const ws = new WebSocket(url); this.ws = ws;
    ws.onopen = () => { ws.send('NICK justinfan' + Math.floor(1e4 + Math.random() * 8e4)); ws.send('JOIN #' + this.channel); this.state = 'listening'; }; ws.onerror = () => { this.state = 'chat unreachable, keys only'; }; ws.onclose = () => { if (this.ws === ws && this.state === 'listening') this.state = 'disconnected'; };
    ws.onmessage = e => { for (const l of String(e.data).split('\r\n')) { if (l.startsWith('PING')) { ws.send('PONG' + l.slice(4)); continue; } const m = /^(?:@\S+ )?:([^!]+)!\S+ PRIVMSG #\S+ :\s*([123])\s*$/.exec(l); if (m) this.vote(m[1], +m[2] - 1); } };
  }
  open(options: number[], secs: number) { this.options = options; this.seen.clear(); this.left = secs; }
  vote(who: string, i: number) { if (this.options.length && i >= 0 && i < this.options.length) this.seen.set(who, i); }
  get tally() { const t = this.options.map(() => 0); for (const v of this.seen.values()) t[v]++; return t; }
  /** Advance the poll. Returns the winning option once, when time runs out. */
  tick(dt: number): number | null { if (!this.options.length) return null; this.left -= dt; if (this.left > 0) return null; const t = this.tally, m = Math.max(...t), best = t.map((v, i) => [v, i]).filter(([v]) => v === m); const win = this.options[best[Math.floor(Math.random() * best.length)][1]]; this.options = []; return win; }
  close() { const w = this.ws; this.ws = null; w?.close(); this.options = []; this.state = 'off'; }
}
