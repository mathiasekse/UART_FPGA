// ESP32-program for demo og test av UART-en i FPGA-en (DE10-Lite).
// Dekker det som vises i videoen: ekko, 7-segment (HEX1/HEX0), knappen KEY0,
// baudvalg med SW3–SW0 og byger. Den eldre testmenyen ligger i testmeny/main.cpp.
//
// Serial Monitor: 115200 baud, linjeslutt Newline (monitor_eol = LF).
// Skriv en kommando + Enter. Alt annet sendes som tekst til FPGA-en.
//
// Kobling:  ESP32 GPIO17 (TX) -> FPGA uart_rx_pin (Arduino IO0)
//           ESP32 GPIO16 (RX) <- FPGA uart_tx_pin (Arduino IO1)
//           GND til GND, begge sider 3,3 V
#include <Arduino.h>

constexpr int      ESP_RX_PIN   = 16;  // fra FPGA uart_tx_pin
constexpr int      ESP_TX_PIN   = 17;  // til FPGA uart_rx_pin
constexpr uint32_t START_BAUD   = 115200;
constexpr int      MAX_BURST    = 256;

uint32_t currentBaud = START_BAUD;
String   line;

// Baudratene FPGA-en kan velge med SW3–SW0 (uart_baud_select)
struct BaudSetting { const char *sw; uint32_t baud; };
const BaudSetting BAUDS[] = {
  {"0000", 115200}, {"0001", 100000}, {"0010", 200000}, {"0011", 300000},
  {"0100", 400000}, {"0101", 500000}, {"0110", 600000}, {"0111", 700000},
  {"1000", 800000}, {"1001", 900000}, {"1010", 1000000},
};
constexpr int NUM_BAUDS = sizeof(BAUDS) / sizeof(BAUDS[0]);

// ---------- Hjelpefunksjoner ----------

static void flushRx() {
  while (Serial2.available()) Serial2.read();
}

static void fpgaBegin(uint32_t baud) {
  Serial2.end();
  Serial2.begin(baud, SERIAL_8N1, ESP_RX_PIN, ESP_TX_PIN);
  currentBaud = baud;
  delay(5);
  flushRx();
  Serial.printf("[ESP32] Baudrate mot FPGA: %lu\n", (unsigned long)baud);
}

static const char *switchesFor(uint32_t baud) {
  for (int i = 0; i < NUM_BAUDS; i++)
    if (BAUDS[i].baud == baud) return BAUDS[i].sw;
  return nullptr;
}

// Sender ett tegn og venter på ekko. Returnerer tegnet, eller -1 ved timeout.
static int echoByte(uint8_t b, uint32_t timeoutMs = 20) {
  flushRx();
  Serial2.write(b);
  uint32_t t = millis();
  while (!Serial2.available()) {
    if (millis() - t > timeoutMs) return -1;
  }
  return Serial2.read();
}

// Slik viser uart_seg7_pkg et hex-siffer (B og D er små bokstaver på displayet)
static char segChar(uint8_t nibble) {
  return "0123456789AbCdEF"[nibble & 0x0F];
}

static void printDisplay(uint8_t v) {
  Serial.printf("HEX1 HEX0 skal vise: %c %c", segChar(v >> 4), segChar(v));
  if (v >= 0x20 && v < 0x7F) Serial.printf("   (tegnet '%c')", (char)v);
  Serial.println();
}

// Venter på én linje fra Serial Monitor. Returnerer false ved timeout (0 = vent for alltid).
static bool readLineBlocking(String &out, uint32_t timeoutMs = 0) {
  out = "";
  uint32_t t = millis();
  while (true) {
    while (Serial.available()) {
      char c = Serial.read();
      if (c == '\r') continue;
      if (c == '\n') { out.trim(); return true; }
      out += c;
    }
    if (timeoutMs && millis() - t > timeoutMs) return false;
    delay(1);
  }
}

static bool userAborted() {
  if (!Serial.available()) return false;
  while (Serial.available()) Serial.read();
  return true;
}

static void printNoResponseHelp() {
  Serial.println("  Ingen respons. Sjekk:");
  Serial.println("  - at KEY1 (reset) ikke holdes inne, og at FPGA-en er programmert");
  Serial.println("  - at TX og RX er krysset, og at GND er koblet");
  Serial.printf ("  - at SW3-SW0 står på %s (samme baudrate som ESP32)\n",
                 switchesFor(currentBaud) ? switchesFor(currentBaud) : "riktig verdi");
}

// ---------- Tester ----------

// kobling: er linja fra FPGA-en koblet og drevet høy?
static void cmdWiring() {
  Serial.println("\n[kobling] Nivå på ESP32 RX (GPIO16)");
  Serial2.end();
  pinMode(ESP_RX_PIN, INPUT_PULLUP);
  delay(5);
  int medOpp = digitalRead(ESP_RX_PIN);
  pinMode(ESP_RX_PIN, INPUT_PULLDOWN);
  delay(5);
  int medNed = digitalRead(ESP_RX_PIN);

  if (medOpp && medNed)        Serial.println("OK: FPGA driver linja høy (hvilenivå).");
  else if (!medOpp && !medNed) Serial.println("FEIL: linja holdes lav. Holdes KEY1 (reset) inne, eller er pinnen feil?");
  else                         Serial.println("FEIL: linja flyter. FPGA TX er ikke koblet, FPGA er ikke programmert, eller GND mangler.");
  fpgaBegin(currentBaud);
}

// ekko: ett tegn fram og tilbake
static void cmdEcho() {
  Serial.println("\n[ekko] Sender 0x55");
  int r = echoByte(0x55);
  if (r == 0x55)  Serial.println("OK: fikk 0x55 tilbake.");
  else if (r < 0) printNoResponseHelp();
  else            Serial.printf("FEIL: fikk 0x%02X (feil i bit 0x%02X)\n", r, r ^ 0x55);
}

// hex XX: send én bestemt byte og vis hva displayet skal vise
static void cmdHex(const String &arg) {
  String a = arg;
  a.trim();
  if (a.startsWith("0x") || a.startsWith("0X")) a = a.substring(2);
  char *end = nullptr;
  long v = strtol(a.c_str(), &end, 16);
  if (a.length() == 0 || a.length() > 2 || *end != '\0' || v < 0 || v > 255) {
    Serial.println("Bruk: hex XX, der XX er 00 til FF. Eksempel: hex 41");
    return;
  }
  Serial.printf("\n[hex] Sender 0x%02X\n", (int)v);
  int r = echoByte((uint8_t)v);
  if (r == v)     Serial.printf("Ekko OK: 0x%02X\n", r);
  else if (r < 0) printNoResponseHelp();
  else            Serial.printf("FEIL: ekko 0x%02X\n", r);
  printDisplay((uint8_t)v);
}

// hexdemo: går gjennom verdier med pause, så displayet kan følges
static void cmdHexDemo() {
  const uint8_t vals[] = {0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77,
                          0x88, 0x99, 0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF,
                          0x12, 0x34, 0x56, 0x78, 0x9A, 0xBC, 0xDE, 0xF0, 0x41};
  const int n = sizeof(vals);
  Serial.printf("\n[hexdemo] %d verdier, 1 s mellom hver. Trykk Enter for å stoppe.\n", n);
  int feil = 0;
  for (int i = 0; i < n; i++) {
    int r = echoByte(vals[i]);
    Serial.printf("0x%02X  ekko %s  ", vals[i], r == vals[i] ? "OK  " : "FEIL");
    if (r != vals[i]) feil++;
    printDisplay(vals[i]);
    uint32_t t = millis();
    while (millis() - t < 1000) {
      if (userAborted()) { Serial.println("Stoppet."); return; }
      delay(5);
    }
  }
  Serial.printf("Ferdig: %d av %d ekko riktig.\n", n - feil, n);
}

// alle: alle 256 byte-verdier, med oversikt over hvilke bit som er feil
static bool runAllBytes(bool verbose) {
  int ingen = 0, feil = 0;
  int bitFeil[8] = {0};
  for (int b = 0; b < 256; b++) {
    int r = echoByte((uint8_t)b);
    if (r < 0) {
      ingen++;
    } else if (r != b) {
      feil++;
      for (int i = 0; i < 8; i++)
        if (((r ^ b) >> i) & 1) bitFeil[i]++;
    }
  }
  if (verbose || ingen || feil)
    Serial.printf("  Alle 256 verdier: ingen respons %d, feil verdi %d\n", ingen, feil);
  if (feil) {
    Serial.print("  Feil per bit (bit 0 til 7): ");
    for (int i = 0; i < 8; i++) Serial.printf("%d ", bitFeil[i]);
    Serial.println();
  }
  return !ingen && !feil;
}

// alle [ms] / 3 [ms]: alle 256 verdier en etter en, med pause så displayet kan følges.
// Med pause (standard 150 ms) skrives hver verdi og hva HEX1/HEX0 skal vise. Enter stopper.
static void cmdAll(const String &arg) {
  int pauseMs = arg.length() ? arg.toInt() : 150;
  if (pauseMs < 0 || pauseMs > 5000) { Serial.println("Bruk: alle [pause i ms, 0-5000] eller 3 [ms]"); return; }
  Serial.printf("\n[alle] 256 verdier på %lu baud, %d ms mellom hver. Enter stopper.\n",
                (unsigned long)currentBaud, pauseMs);
  if (pauseMs == 0) {
    if (runAllBytes(true)) Serial.println("OK: alle 256 verdier kom tilbake riktig.");
    Serial.println("Displayet skal nå vise F F (siste verdi 0xFF).");
    return;
  }
  int ingen = 0, feil = 0;
  for (int b = 0; b < 256; b++) {
    int r = echoByte((uint8_t)b);
    if (r < 0) ingen++;
    else if (r != b) feil++;
    Serial.printf("0x%02X  ekko %s  ", b, r == b ? "OK  " : (r < 0 ? "INGEN" : "FEIL"));
    printDisplay((uint8_t)b);
    uint32_t t = millis();
    while (millis() - t < (uint32_t)pauseMs) {
      if (userAborted()) { Serial.printf("Stoppet etter %d verdier.\n", b + 1); return; }
      delay(1);
    }
  }
  Serial.printf("Ferdig: ingen respons %d, feil verdi %d av 256.\n", ingen, feil);
}

// burst N: N tegn uten pause, ekkoet sjekkes tegn for tegn
static bool runBurst(int n, bool show) {
  static const char ALFA[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
  static uint8_t tx[MAX_BURST], rx[MAX_BURST];
  for (int i = 0; i < n; i++) tx[i] = ALFA[i % (sizeof(ALFA) - 1)];

  flushRx();
  Serial2.write(tx, n);  // driveren sender tegnene uten pause mellom dem
  int got = 0;
  uint32_t last = millis();
  while (got < n && millis() - last < 50) {
    while (Serial2.available() && got < n) { rx[got++] = Serial2.read(); last = millis(); }
  }
  int feil = 0;
  for (int i = 0; i < got; i++) if (rx[i] != tx[i]) feil++;

  if (show) {
    Serial.print("  Sendt:  "); Serial.write(tx, n);   Serial.println();
    Serial.print("  Ekko:   "); Serial.write(rx, got); Serial.println();
  }
  Serial.printf("  Byge på %d tegn: mottatt %d, feil verdi %d\n", n, got, feil);
  return got == n && feil == 0;
}

static void cmdBurst(const String &arg) {
  int n = arg.length() ? arg.toInt() : 32;
  if (n < 1 || n > MAX_BURST) { Serial.printf("Bruk: burst [1-%d]\n", MAX_BURST); return; }
  Serial.printf("\n[burst] %d tegn tett på %lu baud\n", n, (unsigned long)currentBaud);
  if (runBurst(n, true)) Serial.println("OK: alle tegnene kom tilbake i riktig rekkefølge.");
  uint8_t lastChar = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"[(n - 1) % 62];
  printDisplay(lastChar);
}

// knapp: tar imot det FPGA-en sender når KEY0 trykkes
static void cmdButton() {
  Serial.println("\n[knapp] Trykk KEY0 innen 10 s (SW4 nede = 'A', SW4 oppe = \"Hello UART\").");
  flushRx();
  static uint8_t buf[64];
  int got = 0;
  uint32_t start = millis(), last = 0;
  while (millis() - start < 10000) {
    while (Serial2.available() && got < (int)sizeof(buf)) { buf[got++] = Serial2.read(); last = millis(); }
    if (got && millis() - last > 100) break;  // ferdig når det har vært stille i 100 ms
  }
  if (!got) { Serial.println("Ingen tegn mottatt. Trykket du KEY0, og står baudraten likt?"); return; }

  Serial.print("Tekst: ");
  for (int i = 0; i < got; i++) {
    if (buf[i] == '\n') Serial.print("\\n");
    else Serial.write(buf[i]);
  }
  Serial.print("\nHex:   ");
  for (int i = 0; i < got; i++) Serial.printf("%02X ", buf[i]);
  Serial.println();

  if (got == 1 && buf[0] == 'A')
    Serial.println("OK: 'A' (SW4 nede).");
  else if (got == 11 && memcmp(buf, "Hello UART\n", 11) == 0)
    Serial.println("OK: \"Hello UART\" + linjeskift (SW4 oppe).");
  else
    Serial.println("Uventet innhold. Ble KEY0 trykket flere ganger?");
  Serial.println("HEX endrer seg ikke: displayet viser bare det FPGA-en mottar.");
}

// sveip: går gjennom alle bryterstillinger med ekko-, 256- og byge-test
static void cmdSweep() {
  Serial.println("\n[sveip] For hver baudrate: sett bryterne, trykk Enter.");
  Serial.println("        s + Enter hopper over, q + Enter avslutter.");
  bool ok[NUM_BAUDS];
  bool run[NUM_BAUDS] = {false};
  for (int i = 0; i < NUM_BAUDS; i++) {
    Serial.printf("\nSett SW3-SW0 = %s (%lu baud) og trykk Enter: ",
                  BAUDS[i].sw, (unsigned long)BAUDS[i].baud);
    String svar;
    readLineBlocking(svar);
    if (svar == "q") break;
    if (svar == "s") { Serial.println("hoppet over"); continue; }
    Serial.println();
    fpgaBegin(BAUDS[i].baud);
    int r = echoByte(0x55);
    bool echoOk = (r == 0x55);
    Serial.printf("  Ekko 0x55: %s\n", echoOk ? "OK" : (r < 0 ? "ingen respons" : "feil verdi"));
    bool allOk   = echoOk && runAllBytes(false);
    bool burstOk = echoOk && runBurst(64, false);
    ok[i]  = echoOk && allOk && burstOk;
    run[i] = true;
    Serial.printf("  => %s\n", ok[i] ? "OK" : "FEIL");
  }
  Serial.println("\nOppsummering:");
  for (int i = 0; i < NUM_BAUDS; i++)
    if (run[i]) Serial.printf("  %s  %7lu baud  %s\n", BAUDS[i].sw, (unsigned long)BAUDS[i].baud, ok[i] ? "OK" : "FEIL");
  Serial.println("\nSett SW3-SW0 tilbake til 0000.");
  fpgaBegin(START_BAUD);
}

static void printHelp() {
  Serial.println();
  Serial.println("=== UART-test mot DE10-Lite ===");
  Serial.println("tekst          sendes til FPGA-en (uten linjeskift), ekkoet skrives ut");
  Serial.println("@<baud>        bytter baudrate, f.eks. @1000000. Sett SW3-SW0 først");
  Serial.println("kobling        sjekker at FPGA-en driver RX-linja høy");
  Serial.println("ekko           sender 0x55 og sjekker ekkoet");
  Serial.println("hex XX         sender byten XX (00-FF) og viser hva HEX1/HEX0 skal vise");
  Serial.println("hexdemo        går gjennom 25 verdier med 1 s pause, følg med på displayet");
  Serial.println("alle [ms] / 3  sender 00 til FF med pause (standard 150 ms), følg displayet. alle 0 = raskt");
  Serial.println("burst [N]      sender N tegn tett (standard 32) og sjekker ekkoet");
  Serial.println("knapp          venter på KEY0 og sjekker 'A' / \"Hello UART\"");
  Serial.println("sveip          tester alle baudratene, du stiller bryterne underveis");
  Serial.println("hjelp          viser denne lista");
  Serial.printf ("Nå: %lu baud, SW3-SW0 = %s\n", (unsigned long)currentBaud,
                 switchesFor(currentBaud) ? switchesFor(currentBaud) : "(ingen bryterstilling)");
}

void setup() {
  Serial.begin(115200);
  delay(500);
  fpgaBegin(START_BAUD);
  printHelp();
}

void loop() {
  // Alt FPGA-en sender (ekko og knappetrykk) skrives rett ut
  while (Serial2.available()) Serial.write(Serial2.read());

  // Les én linje fra Serial Monitor
  while (Serial.available()) {
    char c = Serial.read();
    if (c == '\r') continue;
    if (c != '\n') { line += c; continue; }

    String cmd = line;
    line = "";
    String arg;
    int sp = cmd.indexOf(' ');
    String word = sp < 0 ? cmd : cmd.substring(0, sp);
    if (sp >= 0) arg = cmd.substring(sp + 1);

    if (cmd.startsWith("@")) {
      long baud = cmd.substring(1).toInt();
      if (baud > 0) {
        fpgaBegin(baud);
        const char *sw = switchesFor(baud);
        if (sw) Serial.printf("[ESP32] SW3-SW0 skal stå på %s\n", sw);
        else    Serial.println("[ESP32] Advarsel: FPGA-en har ingen bryterstilling for denne baudraten.");
      }
    }
    else if (word == "kobling") cmdWiring();
    else if (word == "ekko")    cmdEcho();
    else if (word == "hex")     cmdHex(arg);
    else if (word == "hexdemo") cmdHexDemo();
    else if (word == "alle" || word == "3") cmdAll(arg);
    else if (word == "burst")   cmdBurst(arg);
    else if (word == "knapp")   cmdButton();
    else if (word == "sveip")   cmdSweep();
    else if (word == "hjelp" || word == "?") printHelp();
    else if (cmd.length() > 0) {
      Serial.printf("\n> %s\n", cmd.c_str());
      Serial2.print(cmd);  // Enter sendes ikke, så HEX viser siste tegn
    }
  }
}
