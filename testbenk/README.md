# Testbenker

Alle testbenkene for UART-en ligger i denne mappa.

| Fil | Tester | Resultat (19.12.2026, GHDL 4.1) |
|---|---|---|
| `uart_top_level_module_tb.vhd` | Systemtest av hele toppmodulen. Testbenken spiller ESP32: sender rammer inn på `uart_rx_pin` og dekoder ekkoet på `uart_tx_pin`. T1 ekko og bittid på alle 11 baudrater, T2 alle 256 verdier per baudrate, T3 burst med 100 tegn, T4 toleranse for baudavvik (−7 til +7 %), T5 rammefeil, falske startbit og støypulser, T6 7-segment, LED og knapp | 0 feil |
| `uart_rx_parity_tb.vhd` | `uart_tx` koblet rett til `uart_rx`: alle 256 verdier med paritet av, odde og like (generic `PARITY_MODE`), og en ramme med feil paritetsbit | 0 feil |
| `uart_fifo_tb.vhd` | `uart_fifo`: rekkefølge, full og tom, overflyt, lesing fra tom FIFO, samtidig skriv og les, pekere som går rundt | 0 feil |

Testbenkene sjekker resultatet selv og skriver én linje per test til en resultatfil. Filene fra siste kjøring ligger i [`resultater/`](resultater/), sammen med figurene som er brukt i databladet.

## Kjøre med GHDL

Fra rotmappen i repoet, først designet i kompileringsrekkefølgen fra README, så testbenkene:

```
ghdl -a --std=08 -frelaxed src/uart_config_pkg.vhd src/common/parity/uart_parity_pkg.vhd src/ctrl/hex_display/uart_seg7_pkg.vhd \
  src/common/baud/uart_baud_clk_generator.vhd src/common/synchroniser/uart_synchroniser.vhd src/common/edge_detector/uart_edge_detector.vhd \
  src/rx/shift_register/uart_shift_register.vhd src/rx/fifo/uart_fifo.vhd src/tx/serialiser/uart_serialiser.vhd \
  src/ctrl/hex_display/uart_hex_display.vhd src/ctrl/pulse_stretcher/uart_pulse_stretcher.vhd src/ctrl/loopback/uart_loopback.vhd \
  src/ctrl/baud_select/uart_baud_select.vhd src/ctrl/button_tx/uart_button_tx.vhd \
  src/rx/uart_rx.vhd src/tx/uart_tx.vhd src/ctrl/uart_ctrl.vhd src/top_level/uart_top_level_module.vhd
ghdl -a --std=08 -frelaxed testbenk/uart_top_level_module_tb.vhd testbenk/uart_rx_parity_tb.vhd testbenk/uart_fifo_tb.vhd

ghdl -e --std=08 -frelaxed uart_top_level_module_tb
ghdl -r --std=08 -frelaxed uart_top_level_module_tb                  # hele systemtesten, ca. 2 min
ghdl -r --std=08 -frelaxed uart_top_level_module_tb -gRUN_ALL=false --vcd=wave.vcd   # ett tegn, for bølgeform

ghdl -e --std=08 -frelaxed uart_rx_parity_tb
ghdl -r --std=08 -frelaxed uart_rx_parity_tb -gPARITY_MODE=1 -gRESULT_FILE=sim_paritet_1.txt

ghdl -e --std=08 -frelaxed uart_fifo_tb
ghdl -r --std=08 -frelaxed uart_fifo_tb
```

Figurene lages fra resultatfilene og VCD-filen med skriptene i [`skript/`](skript/) (Python med matplotlib):

```
python3 testbenk/skript/plot_wave.py wave.vcd <utmappe>
python3 testbenk/skript/plot_tol.py sim_resultater.txt <utmappe>
```

