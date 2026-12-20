# UART_FPGA_REPO

UART implementert i VHDL for FPGA (DE10-Lite, Intel/Altera MAX 10). Prosjekt i IELS3012 Innvevde systemer, NTNU, høsten 2026.

## Status

- Testet på DE10-Lite mot en ESP32 17.12.2026: ekko, alle 256 byteverdier og burst uten feil på alle 11 baudratene. Se [`tools/esp32_test/resultater/`](tools/esp32_test/resultater/).
- Testbenkene i [`testbenk/`](testbenk/) gir 0 feil (GHDL, VHDL-2008).

## Funksjoner

- **Mottaker:** 8x oversampling med flertallsvedtak over 5 prøver midt i hver bit, sjekk av startbit og stoppbit, valgfri paritet og en FIFO på 16 byte.
- **Sender:** valgfri paritet og `tx_ready` som viser om senderen er ledig.
- **Ekko:** alt som mottas sendes tilbake og vises som to hex-siffer på HEX1 og HEX0. LEDR0 lyser kort ved hvert mottatt tegn.
- **Knapp:** sender `A`, eller strengen `Hello UART` og linjeskift, valgt med `str_sel`.
- **Baudrate under kjøring** med fire brytere (`baud_sel`):

| `baud_sel` | Baudrate |
|---|---|
| `0000` | 115 200 (`CFG_BAUDRATE`) |
| `0001` til `1001` | 100 000 til 900 000 i steg på 100 000 |
| `1010` til `1111` | 1 000 000 |

Standardverdiene (50 MHz, 8 databit, ingen paritet, LSB først) står i `src/uart_config_pkg.vhd`. Paritet velges med `CFG_PARITY_MODE` (0 ingen, 1 odde, 2 like) og kan ikke endres under kjøring.

## Struktur

```
src/
  uart_config_pkg.vhd    Felles konfigurasjon (klokke, baudrate, databit, paritet, LED-tid, tegn og streng for knappen)
  common/                Moduler som brukes av flere deler
    baud/                uart_baud_clk_generator
    synchroniser/        uart_synchroniser
    edge_detector/       uart_edge_detector
    parity/              uart_parity_pkg
  rx/                    uart_rx
    shift_register/      uart_shift_register
    fifo/                uart_fifo
  tx/                    uart_tx
    serialiser/          uart_serialiser
  ctrl/                  uart_ctrl
    baud_select/         uart_baud_select
    button_tx/           uart_button_tx
    hex_display/         uart_hex_display og uart_seg7_pkg
    loopback/            uart_loopback
    pulse_stretcher/     uart_pulse_stretcher
  top_level/             uart_top_level_module
testbenk/                Testbenker, resultater og skript for figurene
tools/esp32_test/        ESP32-programmer: demo og test (main.cpp) og eldre testmeny
```

## Navnekonvensjon

Ett felles regelsett for alle moduler og testbenker:

| Hva | Regel | Eksempel |
|---|---|---|
| Entiteter | `snake_case` med prefikset `uart_` | `uart_rx`, `uart_baud_clk_generator` |
| Filer | Samme navn som entiteten, én entity per fil | `uart_rx.vhd` |
| Porter og signaler | `snake_case` | `rx_data`, `baud_clk` |
| Porter mellom modulene | Suffiks `_i` for inn og `_o` for ut | `rx_data_o`, `tx_start_i` |
| Generics, konstanter og tilstander | `UPPER_CASE` | `DATA_WIDTH`, `CLK_FREQ`, `IDLE` |
| Aktiv lav | Suffiks `_n` | `rst_n` |
| Testbenker | Suffiks `_tb`, arkitektur `tb` | `uart_rx_tb` |
| Pakker | Suffiks `_pkg` | `uart_seg7_pkg` |
| Arkitekturer | `rtl` for moduler, `tb` for testbenker | |
| Pinner | `uart` i stedet for `rs232` | `uart_rx_pin`, `uart_tx_pin` |
| Etiketter | `i_` for instanser, `p_` for prosesser, `g_` for generate | `i_uart_tx`, `p_test` |

Samme begrep har samme navn overalt: `clk`, `rst_n`, `rx_data`, `rx_irq`, `rx_irq_clear`, `tx_data`, `tx_start`, `tx_ready`, `baudrate`, `DATA_WIDTH` og `CLK_FREQ` (`SYS_CLK_FREQ` i toppmodulen). Alle moduler bruker aktiv lav reset.

## Moduler

| Modul | Fil |
|---|---|
| uart_config_pkg | [`src/uart_config_pkg.vhd`](src/uart_config_pkg.vhd) |
| uart_parity_pkg | [`src/common/parity/uart_parity_pkg.vhd`](src/common/parity/uart_parity_pkg.vhd) |
| uart_baud_clk_generator | [`src/common/baud/uart_baud_clk_generator.vhd`](src/common/baud/uart_baud_clk_generator.vhd) |
| uart_synchroniser | [`src/common/synchroniser/uart_synchroniser.vhd`](src/common/synchroniser/uart_synchroniser.vhd) |
| uart_edge_detector | [`src/common/edge_detector/uart_edge_detector.vhd`](src/common/edge_detector/uart_edge_detector.vhd) |
| uart_rx | [`src/rx/uart_rx.vhd`](src/rx/uart_rx.vhd) |
| uart_shift_register | [`src/rx/shift_register/uart_shift_register.vhd`](src/rx/shift_register/uart_shift_register.vhd) |
| uart_fifo | [`src/rx/fifo/uart_fifo.vhd`](src/rx/fifo/uart_fifo.vhd) |
| uart_tx | [`src/tx/uart_tx.vhd`](src/tx/uart_tx.vhd) |
| uart_serialiser | [`src/tx/serialiser/uart_serialiser.vhd`](src/tx/serialiser/uart_serialiser.vhd) |
| uart_ctrl | [`src/ctrl/uart_ctrl.vhd`](src/ctrl/uart_ctrl.vhd) |
| uart_baud_select | [`src/ctrl/baud_select/uart_baud_select.vhd`](src/ctrl/baud_select/uart_baud_select.vhd) |
| uart_button_tx | [`src/ctrl/button_tx/uart_button_tx.vhd`](src/ctrl/button_tx/uart_button_tx.vhd) |
| uart_hex_display | [`src/ctrl/hex_display/uart_hex_display.vhd`](src/ctrl/hex_display/uart_hex_display.vhd) |
| uart_loopback | [`src/ctrl/loopback/uart_loopback.vhd`](src/ctrl/loopback/uart_loopback.vhd) |
| uart_pulse_stretcher | [`src/ctrl/pulse_stretcher/uart_pulse_stretcher.vhd`](src/ctrl/pulse_stretcher/uart_pulse_stretcher.vhd) |
| uart_top_level_module | [`src/top_level/uart_top_level_module.vhd`](src/top_level/uart_top_level_module.vhd) |

## Kort om modulene

### Konfigurasjon

- **uart_config_pkg**: felles konstanter: `CFG_CLK_FREQ`, `CFG_BAUDRATE`, `CFG_DATA_WIDTH`, `CFG_PARITY_MODE`, `CFG_SHIFT_DIRECTION`, `CFG_LED_TIME_MS`, `CFG_DEFINED_BYTE` og `CFG_DEFINED_STRING`. Verdiene endres bare her.

### Felles (`src/common/`)

- **uart_baud_clk_generator**: lager et fast antall pulser (`NUMBER_OF_CLOCKS`) for hver `start`, med raten fra `rate_i`. Raten leses ved start, så den kan endres mellom tegn. Mottakeren kjører den 8 ganger raskere enn baudraten.
- **uart_synchroniser**: to flip-flopper i serie som synkroniserer et asynkront signal til systemklokka.
- **uart_edge_detector**: gir en puls på én klokkeperiode når et synkronisert signal går fra `'1'` til `'0'`. Brukes til startbiten i `uart_rx` og til knappen i `uart_button_tx`.
- **uart_parity_pkg**: funksjon som regner ut paritetsbiten (1 odde, 2 like). Brukes av `uart_rx` og `uart_tx`.

### Mottaker (`src/rx/`)

- **uart_rx**: tilstandsmaskin (IDLE, START_BAUD, COLLECT_DATA, CHECK_FRAME, ASSERT_IRQ). Oppdager startbiten som en fallende flanke, teller 8 pulser per bit og avgjør hver bit med flertallsvedtak over 5 prøver rundt midten. Startbiten må være lav midt i biten, stoppbiten må være `'1'`, og pariteten må stemme. Ellers forkastes tegnet. Gyldige tegn legges i FIFO-en. `rx_irq_o` er høy så lenge FIFO-en ikke er tom, `rx_data_o` er eldste tegn, og `rx_irq_clear_i` fjerner det.
  - **uart_shift_register**: samler de serielle bitene til et parallelt ord. Lengde og retning settes med generics.
  - **uart_fifo**: FIFO på 16 byte. Nye tegn kastes når den er full.

### Sender (`src/tx/`)

- **uart_tx**: pakker dataordet med startbit, eventuell paritetsbit og stoppbit, og sender det på `uart_tx_pin_o`. `tx_ready_o` er høy når senderen er ledig, og en `tx_start_i` mens den er opptatt ignoreres.
  - **uart_serialiser**: gjør rammen om til en seriell bitstrøm, laveste bit først.

### Kontroll (`src/ctrl/`)

- **uart_ctrl**: sitter mellom mottaker og sender. Gir knappen prioritet foran loopback når senderen er ledig, og gir baudraten videre til RX og TX.
  - **uart_baud_select**: synkroniserer `baud_sel` og gjør den om til en baudrate (tabellen over).
  - **uart_button_tx**: sender `CFG_DEFINED_BYTE` eller `CFG_DEFINED_STRING` ved knappetrykk, valgt med `str_sel`.
  - **uart_loopback**: sender mottatte tegn rett tilbake (ekko).
  - **uart_hex_display**: viser siste mottatte tegn som to hex-siffer på 7-segment.
  - **uart_pulse_stretcher**: lyser LED-en i `CFG_LED_TIME_MS` ved hvert mottatt tegn.

### Toppmodul (`src/top_level/`)

- **uart_top_level_module**: kobler `uart_rx`, `uart_tx` og `uart_ctrl` til pinnene på DE10-Lite. Porter: `clk`, `rst_n` (aktiv lav), `uart_rx_pin`, `uart_tx_pin`, `hex1`, `hex0`, `led_en`, `btn_in`, `str_sel` og `baud_sel(3 downto 0)`. Pinnetilordningen står under.

### Pinnetilordning (DE10-Lite)

Brikken er MAX 10 `10M50DAF484C7G`. Alle pinnene bruker I/O-standard 3.3-V LVTTL. Quartus-prosjektet ligger ikke i repoet.

| Port | Pinne | Signal på kortet |
|---|---|---|
| `clk` | `PIN_P11` | `MAX10_CLK1_50` (50 MHz) |
| `rst_n` | `PIN_A7` | `KEY1` |
| `btn_in` | `PIN_B8` | `KEY0` |
| `baud_sel[0]` til `baud_sel[3]` | `PIN_C10`, `PIN_C11`, `PIN_D12`, `PIN_C12` | `SW0` til `SW3` |
| `str_sel` | `PIN_A12` | `SW4` |
| `led_en` | `PIN_A8` | `LEDR0` |
| `uart_rx_pin` | `PIN_AB5` | `Arduino_IO0` |
| `uart_tx_pin` | `PIN_AB6` | `Arduino_IO1` |
| `hex1[0]` til `hex1[7]` | `PIN_C14`, `PIN_E15`, `PIN_C15`, `PIN_C16`, `PIN_E16`, `PIN_D17`, `PIN_C17`, `PIN_D15` | `HEX0` (høyre siffer) |
| `hex0[0]` til `hex0[7]` | `PIN_C18`, `PIN_D18`, `PIN_E18`, `PIN_B16`, `PIN_A17`, `PIN_A18`, `PIN_B17`, `PIN_A16` | `HEX1` (venstre siffer) |

`seg7_1` (øverste siffer) fra `uart_ctrl` er koblet til porten `hex0`, og `seg7_0` til `hex1`. I Quartus-prosjektet er `hex0` koblet til de fysiske HEX1-pinnene og `hex1` til HEX0-pinnene. Til sammen gir det øverste siffer på HEX1, til venstre, slik man leser et hex-tall.

`KEY0` og `KEY1` er koblet til Schmitt-triggere, så knappene er avprellet og normalt høye. De er lave bare mens du trykker.

Arduino-headeren på DE10-Lite følger Arduino Uno-navnene, så IO0 er RX og IO1 er TX sett fra kortet. ESP32 TX skal derfor til `Arduino_IO0` (`uart_rx_pin`), og ESP32 RX til `Arduino_IO1` (`uart_tx_pin`).

## Kompilering

Filene må kompileres i denne rekkefølgen, fra rotmappen i repoet.

Questa (Windows):

```
vcom -2008 src/uart_config_pkg.vhd src/common/parity/uart_parity_pkg.vhd src/ctrl/hex_display/uart_seg7_pkg.vhd
vcom -2008 src/common/baud/uart_baud_clk_generator.vhd src/common/synchroniser/uart_synchroniser.vhd src/common/edge_detector/uart_edge_detector.vhd
vcom -2008 src/rx/shift_register/uart_shift_register.vhd src/rx/fifo/uart_fifo.vhd src/tx/serialiser/uart_serialiser.vhd
vcom -2008 src/ctrl/hex_display/uart_hex_display.vhd src/ctrl/pulse_stretcher/uart_pulse_stretcher.vhd src/ctrl/loopback/uart_loopback.vhd
vcom -2008 src/ctrl/baud_select/uart_baud_select.vhd src/ctrl/button_tx/uart_button_tx.vhd
vcom -2008 src/rx/uart_rx.vhd src/tx/uart_tx.vhd src/ctrl/uart_ctrl.vhd
vcom -2008 src/top_level/uart_top_level_module.vhd
```

nvc (macOS):

```
nvc --std=2008 -a \
  src/uart_config_pkg.vhd \
  src/common/parity/uart_parity_pkg.vhd \
  src/ctrl/hex_display/uart_seg7_pkg.vhd \
  src/common/baud/uart_baud_clk_generator.vhd \
  src/common/synchroniser/uart_synchroniser.vhd \
  src/common/edge_detector/uart_edge_detector.vhd \
  src/rx/shift_register/uart_shift_register.vhd \
  src/rx/fifo/uart_fifo.vhd \
  src/tx/serialiser/uart_serialiser.vhd \
  src/ctrl/hex_display/uart_hex_display.vhd \
  src/ctrl/pulse_stretcher/uart_pulse_stretcher.vhd \
  src/ctrl/loopback/uart_loopback.vhd \
  src/ctrl/baud_select/uart_baud_select.vhd \
  src/ctrl/button_tx/uart_button_tx.vhd \
  src/rx/uart_rx.vhd \
  src/tx/uart_tx.vhd \
  src/ctrl/uart_ctrl.vhd \
  src/top_level/uart_top_level_module.vhd
```

## Simulering

Testbenkene ligger i [`testbenk/`](testbenk/), med egen [README](testbenk/README.md) som viser hva hver testbenk tester, resultatene og hvordan de kjøres med GHDL. Testbenkene har samme navn som modulen de tester med `_tb` på slutten. Kompiler testbenken etter modulene over, og kjør den med `vsim <navn>_tb` (Questa) eller `nvc --std=2008 -e <navn>_tb` og `nvc --std=2008 -r <navn>_tb --wave=<navn>_tb.fst` (nvc, bølgeformen åpnes i GTKWave). Testbenkene stopper klokka når de er ferdige, så `run -all` stopper av seg selv.

