# ESP32 testprogram

To programmer for ESP32 som tester UART-en i FPGA-en mot toppmodulen (`uart_top_level_module`):

| Fil | Hva det er |
|---|---|
| [`main.cpp`](main.cpp) | Demo- og testprogram for det som vises i videoen: ekko, 7-segment (HEX1/HEX0), knappen KEY0, baudvalg med SW3–SW0 og byger. Tekst du skriver sendes rett til FPGA-en, og testene startes med korte kommandoer |
| [`testmeny/main.cpp`](testmeny/main.cpp) | Det eldre testprogrammet med meny for målinger (rundturstid, baudratetoleranse, korte pulser, langtest). Bare 115200 baud |

Begge er skrevet for ESP32 med PlatformIO og Arduino-rammeverket. Kopier den filen du vil bruke til `src/main.cpp` i et PlatformIO-prosjekt.

## platformio.ini

```
[env:esp32dev]
platform = espressif32
board = esp32dev            ; eller kortet ditt, f.eks. mhetesp32devkit
framework = arduino
monitor_speed = 115200
monitor_eol = LF
```

## Kobling

| ESP32 | DE10-Lite |
|---|---|
| GPIO17 (TX, `Serial2`) | `uart_rx_pin` (`Arduino_IO0`, `PIN_AB5`) |
| GPIO16 (RX, `Serial2`) | `uart_tx_pin` (`Arduino_IO1`, `PIN_AB6`) |
| GND | GND |

Begge sider bruker 3,3 V, 8 databit, ingen paritet og 1 stoppbit. Serial Monitor (USB) går alltid på 115200 baud, uansett hvilken baudrate ESP32 bruker mot FPGA-en.

## Demo- og testprogrammet (`main.cpp`)

Åpne Serial Monitor på 115200 baud med linjeslutt Newline (`monitor_eol = LF` i PlatformIO). Programmet starter på 115200 baud mot FPGA-en, så SW3–SW0 skal stå på `0000`. Skriv en kommando og trykk Enter. Alt som ikke er en kommando, sendes som tekst.

| Kommando | Hva den gjør |
|---|---|
| tekst | Sendes til FPGA-en uten linjeskift og vises som `> tekst`. Ekkoet kommer på linja under, og HEX1/HEX0 viser siste tegn i hex |
| `@<baud>` | Bytter baudrate mot FPGA-en, f.eks. `@1000000`, og skriver hvilken bryterstilling som hører til. Sett SW3–SW0 først |
| `kobling` | Sjekker at FPGA-en driver RX-linja til ESP32 høy (programmert, koblet, ikke i reset) |
| `ekko` | Sender `0x55` og sjekker ekkoet. Gir feilsøkingstips hvis det ikke kommer svar |
| `hex XX` | Sender byten `XX` (`00`–`FF`) og skriver hva HEX1 og HEX0 skal vise, f.eks. `hex 41` gir `4 1` |
| `hexdemo` | Går gjennom 25 verdier (`00`, `11` … `FF`, `12`, `34` … `41`) med 1 s pause, så du kan følge displayet. Enter stopper |
| `alle [ms]` eller `3 [ms]` | Sender alle 256 verdier fra `00` til `FF` med pause (standard 150 ms), og skriver hver verdi og hva HEX1/HEX0 skal vise. `3 500` gir en halv sekund pause, `alle 0` kjører raskt og teller bare feil per bit. Enter stopper |
| `burst [N]` | Sender N tegn helt tett (standard 32, maks 256) og sjekker at alle kommer tilbake i riktig rekkefølge |
| `knapp` | Venter i 10 s på KEY0 og sjekker at det kommer `A` (SW4 nede) eller `Hello UART` og linjeskift (SW4 oppe) |
| `sveip` | Går gjennom alle 11 baudratene. Du stiller SW3–SW0 og trykker Enter for hver, og programmet kjører ekko, alle 256 verdier og en byge på 64 tegn. Til slutt kommer en oppsummering |
| `hjelp` | Viser lista |

Displayet bruker små bokstaver for B og D (`b`, `d`), og programmet skriver dem slik. HEX endrer seg bare for tegn FPGA-en mottar, ikke for tegn den sender etter et trykk på KEY0.

| SW3–SW0 | Baudrate | Kommando |
|---|---|---|
| `0000` | 115200 | `@115200` |
| `0001`–`1001` | 100–900 kbit/s | `@100000` … `@900000` |
| `1010`–`1111` | 1 Mbit/s | `@1000000` |

## Testmenyen (`testmeny/main.cpp`)

Programmet er laget for 115200 baud, så SW3–SW0 må stå på `0000`. Åpne Serial Monitor på 115200 baud og skriv et tegn for å velge test:
| Valg | Test |
|---|---|
| `1` | Kobling: nivå på RX-linja (drevet høy, flyter eller holdes lav) |
| `2` | Enkelt ekko |
| `3` | Alle 256 byte-verdier, med oversikt over feil per bit |
| `4` | Rundturstid, målt til startbit i ekkoet og til tegnet er tilgjengelig |
| `5` | Tegn tett etter hverandre med ulike intervaller |
| `6` | Baudratetoleranse |
| `7` | Korte pulser på inngangen (falsk startbit) |
| `8` | Langtest med 2000 tilfeldige tegn |
| `a` | Kjører 1 til 6 etter hverandre |

Opptak fra kjøring med testmenyen (målt før mottakeren fikk oversampling og FIFO i slutten av november) ligger i [`logikkanalysator/`](logikkanalysator/).

Begge programmene er syntakssjekket mot en enkel mock av Arduino-API-et. Test 4 og 7 i testmenyen bruker flankeavbrudd på RX-pinnen.
