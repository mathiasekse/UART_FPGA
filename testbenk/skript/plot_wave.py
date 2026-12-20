import sys, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
vcd, outdir = sys.argv[1], sys.argv[2]
# --- parse VCD ---
ids = {}; scope = []; data = {}
with open(vcd) as f:
    lines = f.read().split('\n')
i = 0; t = 0
for ln in lines:
    p = ln.split()
    if not p: continue
    if p[0] == '$scope': scope.append(p[2])
    elif p[0] == '$upscope': scope.pop()
    elif p[0] == '$var':
        name = '.'.join(scope + [p[4].split('[')[0]])
        ids.setdefault(p[3], []).append(name); data[name] = []
    elif p[0].startswith('#'): t = int(p[0][1:])
    elif p[0][0] in 'bB':
        for n in ids.get(p[1], []): data[n].append((t, p[0][1:]))
    elif p[0][0] in '01xzuUXZ-' and len(p) == 1 and p[0][1:] in ids:
        for n in ids[p[0][1:]]: data[n].append((t, p[0][0]))
# timescale assumed fs
TS = 1e-9  # fs -> us
TB = 'uart_top_level_module_tb'; D = TB + '.i_dut'; R = D + '.i_uart_rx'
sig = [
 ('uart_rx_pin', TB + '.uart_rx_pin', 'bit'),
 ('uart_rx_synced', R + '.uart_rx_synced', 'bit'),
 ('baud_clk (RX, 8x)', R + '.baud_clk', 'bit'),
 ('bit_count', R + '.bit_count', 'bus'),
 ('rx_shift_en', R + '.rx_shift_en', 'bit'),
 ('rx_push', R + '.rx_push', 'bit'),
 ('rx_irq', D + '.rx_irq', 'bit'),
 ('rx_irq_clear', D + '.rx_irq_clear', 'bit'),
 ('tx_start', D + '.tx_start', 'bit'),
 ('tx_ready', D + '.tx_ready', 'bit'),
 ('led_en', TB + '.led_en', 'bit'),
 ('uart_tx_pin', TB + '.uart_tx_pin', 'bit'),
]
def val(v, kind):
    if kind == 'bus':
        try: return str(int(v, 2))
        except: return v
    return 1 if v == '1' else 0
def plot(t0, t1, fname, sigs, w=10):
    fig, ax = plt.subplots(figsize=(w, 0.5 * len(sigs) + 0.6))
    ink = '#191919'; blue = '#257de0'; grid = '#d9d9d9'
    for k, (label, name, kind) in enumerate(sigs):
        y = (len(sigs) - 1 - k) * 1.5
        ev = [(tt * TS - OFF, v) for tt, v in data[name]]
        # build step from events within window
        pts = []; cur = None
        for tt, v in ev:
            if tt <= t0: cur = v
            elif tt < t1: pts.append((tt, v))
        seq = [(t0, cur)] + pts
        if kind == 'bit':
            xs, ys = [], []
            for j, (tt, v) in enumerate(seq):
                yy = y + 0.9 * val(v, 'bit')
                if xs: xs.append(tt); ys.append(ys[-1])
                xs.append(tt); ys.append(yy)
            xs.append(t1); ys.append(ys[-1])
            ax.plot(xs, ys, color=blue, lw=1.4, drawstyle='default')
        else:
            bounds = [tt for tt, _ in seq] + [t1]
            for j, (tt, v) in enumerate(seq):
                a, b = bounds[j], bounds[j + 1]
                ax.plot([a, b], [y, y], color=blue, lw=1.2); ax.plot([a, b], [y + 0.9, y + 0.9], color=blue, lw=1.2)
                ax.plot([a, a], [y, y + 0.9], color=blue, lw=1.2)
                if (b - a) > (t1 - t0) * 0.02:
                    ax.text((a + b) / 2, y + 0.45, val(v, 'bus'), ha='center', va='center', fontsize=8, color=ink)
        ax.text(t0 - (t1 - t0) * 0.01, y + 0.45, label, ha='right', va='center', fontsize=9, family='monospace', color=ink)
    ax.set_xlim(t0, t1); ax.set_ylim(-0.4, len(sigs) * 1.5)
    ax.set_yticks([]); ax.set_xlabel('Tid etter fallende flanke på uart_rx_pin [µs]', color=ink)
    for s in ('left', 'right', 'top'): ax.spines[s].set_visible(False)
    ax.spines['bottom'].set_color('#999999'); ax.tick_params(colors='#666666')
    ax.grid(axis='x', color=grid, lw=0.6)
    fig.tight_layout(); fig.savefig(f'{outdir}/{fname}.pdf'); fig.savefig(f'{outdir}/{fname}.png', dpi=150)
# find start
OFF = [tt for tt, v in data[TB + '.uart_rx_pin'] if v == '0'][0] * TS
plot(-1, 185, 'sim_ekko_ramme', sig)
plot(-0.5, 13, 'sim_startbit_sampling', sig[:5] + [('majority', R + '.majority', 'bit'), ('os_count', R + '.os_count', 'bus')], w=10)

