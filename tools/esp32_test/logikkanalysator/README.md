# Logikkanalysator: målinger mellom ESP32 og FPGA

Opptak av UART-trafikken mellom ESP32 og DE10-Lite, tatt med logikkanalysator 17.11.2026 mens det eldre testprogrammet i [`../testmeny/main.cpp`](../testmeny/main.cpp) kjørte, før mottakeren fikk oversampling og FIFO.

| Fil | Innhold |
|---|---|
| `Table.csv` | Dekodet UART-trafikk (8N1) for kanal Ch1 og Ch2: starttid, varighet, databyte og feilmelding (`framing`) |
| `digital.csv` | Rådata som tidspunkt for hver flanke på Ch1 og Ch2 |
| `digital_1.bin`, `digital_2.bin` | Rå binærfiler fra opptakene |

Filene er eksportert fra analysatorprogrammet og kan åpnes der på nytt for å se bølgeformene.
