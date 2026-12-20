# Resultater fra maskinvaretest
Målt 17.12.2026 på DE10-Lite med ESP32 og programmet [`../main.cpp`](../main.cpp). FPGA-en var kompilert med Quartus Prime 25.1 Lite.

| Fil | Test | Resultat |
|---|---|---|
| [`2026-12-17_sveip.txt`](2026-12-17_sveip.txt) | `sveip`: alle 11 baudratene (SW3–SW0 fra `0000` til `1010`). For hver: ekko av 0x55, alle 256 byte-verdier og en byge på 64 tegn | OK på alle, fra 100 kbit/s til 1 Mbit/s |
| [`2026-12-17_burst100.txt`](2026-12-17_burst100.txt) | `burst 100`: 100 tegn helt tett på 115200 baud | 100 av 100 mottatt, 0 feil |

## Syntese (Quartus Flow Summary, 17.12.2026)

| Ressurs | Brukt |
|---|---|
| Logikkelementer | 400 av 49 760 (< 1 %) |
| Registre | 255 |
| Pinner | 27 av 360 (8 %) |
| Minnebit | 128 av 1 677 312 (FIFO, 16 × 8 bit) |
| Multiplikatorer, PLL | 0 |

