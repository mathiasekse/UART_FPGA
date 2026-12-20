import sys, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
res, outdir = sys.argv[1], sys.argv[2]
d = {}
sec = None
for ln in open(res):
    if ln.startswith('# T'): sec = ln[2:4]
    elif sec == 'T4' and ln[0].isdigit():
        b, p, e = ln.strip().split(';'); d.setdefault(int(b), []).append((int(p), int(e)))
ink, sub, grid = '#191919', '#666666', '#d9d9d9'
cols = {115200: '#257de0', 1000000: '#f47230'}
names = {115200: '115 200 bit/s', 1000000: '1 000 000 bit/s'}
mk = {115200: 'o', 1000000: 's'}
fig, ax = plt.subplots(figsize=(7, 3.4))
ax.axvspan(-5.5, 4.5, color='#eeeeee', zorder=0)
for b, pts in d.items():
    xs = [p for p, _ in pts]; ys = [e / 256 * 100 for _, e in pts]
    ax.plot(xs, ys, color=cols[b], lw=2, marker=mk[b], ms=7, label=names[b], zorder=3,
            markeredgecolor='white', markeredgewidth=1.5)
ax.set_xlabel('Avvik i senderens baudrate [%] (positiv = raskere sender)', color=ink)
ax.set_ylabel('Feil tegn [% av 256]', color=ink)
ax.set_xticks(range(-7, 8)); ax.set_ylim(-3, 100)
ax.grid(axis='y', color=grid, lw=0.6)
for s in ('right', 'top'): ax.spines[s].set_visible(False)
for s in ('left', 'bottom'): ax.spines[s].set_color('#999999')
ax.tick_params(colors=sub)
ax.legend(frameon=False, loc='upper center')
ax.text(-0.5, 60, 'Ingen feil fra −5 % til +4 %\npå begge baudratene', ha='center', fontsize=9, color=sub)
fig.tight_layout(); fig.savefig(f'{outdir}/sim_baudtoleranse.pdf'); fig.savefig(f'{outdir}/sim_baudtoleranse.png', dpi=150)
