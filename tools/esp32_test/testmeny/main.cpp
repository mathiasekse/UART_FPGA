// ESP32 testprogram for feilsøking av UART-en i FPGA-en (ekko-design).
// Åpne Serial Monitor (115200 baud) og skriv et tall eller en bokstav for å velge test.
//
// Kobling:  ESP32 GPIO17 (TX) -> FPGA uart_rx_pin
//           ESP32 GPIO16 (RX) <- FPGA uart_tx_pin
//           GND til GND, begge sider 3,3 V
#include <Arduino.h>

constexpr int      ESP_TX_PIN = 17;
constexpr int      ESP_RX_PIN = 16;
constexpr uint32_t BAUD       = 115200;

volatile uint32_t edgeCount = 0;
volatile uint32_t edgeTime  = 0;   // tidspunkt (us) for første fallende flanke
void IRAM_ATTR onFallingEdge() {
  if (edgeCount == 0) edgeTime = micros();
  edgeCount++;
}

// ---------- Hjelpefunksjoner ----------

static void flushRx() {
  while (Serial2.available()) Serial2.read();
}

static void fpgaBegin(uint32_t baud) {
  Serial2.end();
  Serial2.begin(baud, SERIAL_8N1, ESP_RX_PIN, ESP_TX_PIN);
  delay(5);
  flushRx();
}

// Tegn nummer i i en fast, variert testsekvens
static uint8_t seq(int i) { return (uint8_t)(i * 37 + 11); }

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

// ---------- Tester ----------

// 1: Er linja fra FPGA-en koblet og drevet?
static void testWiring() {
  Serial.println("\n[1] Kobling: nivå på ESP32 RX (GPIO16)");
  Serial2.end();
  pinMode(ESP_RX_PIN, INPUT_PULLUP);
  delay(5);
  int medOpp = digitalRead(ESP_RX_PIN);
  pinMode(ESP_RX_PIN, INPUT_PULLDOWN);
  delay(5);
  int medNed = digitalRead(ESP_RX_PIN);

  if (medOpp && medNed) {
    Serial.println("OK: FPGA driver linja høy (hvilenivå).");
  } else if (!medOpp && !medNed) {
    Serial.println("FEIL: linja holdes lav. Sjekk kortslutning, feil pinne, eller om FPGA-en holder TX lav.");
  } else {
    Serial.println("FEIL: linja flyter. FPGA TX er ikke koblet, FPGA er ikke programmert, eller jord mangler.");
  }
  fpgaBegin(BAUD);
}

// 2: Ett enkelt ekko
static void testBasic() {
  Serial.println("\n[2] Enkelt ekko");
  int r = echoByte(0x55);
  if (r == 0x55) {
    Serial.println("OK: sendte 0x55 og fikk 0x55 tilbake.");
  } else if (r < 0) {
    Serial.println("FEIL: ingen respons. Sjekk:");
    Serial.println("  - Rst er aktiv lav: slipp reset-knappen");
    Serial.println("  - at FPGA-en er programmert");
    Serial.println("  - pinnetilordning, og at TX/RX ikke er byttet om");
    Serial.println("  - at baudrate og klokke stemmer (115200 og 50 MHz)");
  } else {
    Serial.printf("FEIL: sendte 0x55, fikk 0x%02X (avvik 0x%02X)\n", r, r ^ 0x55);
  }
}

// 3: Alle 256 verdier, med oversikt over hvilke bit som er feil
static void testAllBytes() {
  Serial.println("\n[3] Alle 256 byte-verdier");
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
    delay(2);
  }
  Serial.printf("Ingen respons: %d, feil verdi: %d\n", ingen, feil);
  if (feil) {
    Serial.print("Feil per bit (bit 0 til 7): ");
    for (int i = 0; i < 8; i++) Serial.printf("%d ", bitFeil[i]);
    Serial.println();
    Serial.println("Ett bit med mange feil tyder på skiftregister/bitrekkefølge eller samplingstidspunkt.");
  }
  if (!ingen && !feil) Serial.println("OK: alle 256 verdier kom tilbake riktig.");
}

// 4: Rundturstid. Måler to ting:
//    a) tid til første fallende flanke på RX (startbiten i ekkoet), uavhengig av ESP32-driveren
//    b) tid til tegnet er mottatt og tilgjengelig i Serial2 (inkluderer driverens forsinkelse)
static void testLatency() {
  Serial.println("\n[4] Rundturstid (ett tegn)");
  uint32_t flMin = 0xFFFFFFFF, flMax = 0, avMin = 0xFFFFFFFF, avMax = 0;
  uint64_t flSum = 0, avSum = 0;
  int ok = 0;
  for (int i = 0; i < 50; i++) {
    flushRx();
    edgeCount = 0;
    attachInterrupt(digitalPinToInterrupt(ESP_RX_PIN), onFallingEdge, FALLING);
    uint32_t t0 = micros();
    Serial2.write((uint8_t)0x55);
    while (!Serial2.available() && micros() - t0 < 5000) {}
    uint32_t tAv = micros() - t0;
    bool fikk = Serial2.available();
    detachInterrupt(digitalPinToInterrupt(ESP_RX_PIN));
    if (fikk && edgeCount > 0) {
      Serial2.read();
      uint32_t tFl = edgeTime - t0;
      if (tFl < flMin) flMin = tFl;
      if (tFl > flMax) flMax = tFl;
      if (tAv < avMin) avMin = tAv;
      if (tAv > avMax) avMax = tAv;
      flSum += tFl;
      avSum += tAv;
      ok++;
    }
    delay(3);
  }
  if (!ok) {
    Serial.println("FEIL: ingen respons.");
    return;
  }
  Serial.printf("%d av 50 svar\n", ok);
  Serial.printf("  Til startbit i ekkoet: min %u us, snitt %u us, maks %u us\n",
                (unsigned)flMin, (unsigned)(flSum / ok), (unsigned)flMax);
  Serial.printf("  Til tegnet er tilgjengelig: min %u us, snitt %u us, maks %u us\n",
                (unsigned)avMin, (unsigned)(avSum / ok), (unsigned)avMax);
  Serial.println("Forventet startbit ca. 74 us etter start (8,5 bitperioder), pluss litt oppstart.");
  Serial.println("Den siste tiden inneholder også ESP32-driverens forsinkelse og sier lite om FPGA-en.");
}

// 5: Tegn sendt tett etter hverandre. Finner når FPGA-en mister tegn.
static void streamOnce(uint32_t intervalUs, int n, int &got, int &avvik) {
  flushRx();
  int tx = 0, rx = 0;
  avvik = 0;
  uint32_t next = micros();
  uint32_t sist = millis();
  while (rx < n && millis() - sist < 50) {
    if (tx < n && (int32_t)(micros() - next) >= 0) {
      Serial2.write(seq(tx));
      tx++;
      next += intervalUs;
    }
    while (Serial2.available()) {
      int v = Serial2.read();
      if (rx < n && v != seq(rx)) avvik++;
      rx++;
      sist = millis();
    }
  }
  got = rx;
}

static void testStream() {
  Serial.println("\n[5] Tegn tett etter hverandre (100 tegn per rad)");
  Serial.println("Intervall (us): mottatt av 100, avvik fra forventet rekkefølge");
  const uint32_t intervaller[] = {0, 100, 120, 150, 200, 500, 2000};
  for (uint32_t iv : intervaller) {
    int got, avvik;
    streamOnce(iv, 100, got, avvik);
    if (iv == 0) Serial.print("  0 (så tett som mulig): ");
    else         Serial.printf("  %4u: ", (unsigned)iv);
    Serial.printf("%d mottatt, %d avvik\n", got, avvik);
    delay(100);
  }
  Serial.println("Linjehastigheten gir 87 us per tegn, så intervall under ca. 90 us fungerer som 'så tett som mulig'.");
  Serial.println("Avvik etter et tapt tegn gir ofte mange avvik på rad, siden rekkefølgen forskyves.");
}

// 6: Baudratetoleranse
static void testBaud() {
  Serial.println("\n[6] Baudratetoleranse (40 tegn per baudrate)");
  const uint32_t rater[] = {100000, 105000, 110000, 113000, 115200,
                            117000, 120000, 125000, 130000};
  for (uint32_t r : rater) {
    fpgaBegin(r);
    int ok = 0;
    for (int i = 0; i < 40; i++) {
      if (echoByte(seq(i)) == seq(i)) ok++;
      delay(3);
    }
    float avvikProsent = ((float)r - (float)BAUD) * 100.0f / (float)BAUD;
    Serial.printf("  %6u baud (%+.1f %%): %d av 40 riktig\n", (unsigned)r, avvikProsent, ok);
  }
  fpgaBegin(BAUD);
}

// 7: Korte støypulser på inngangen. Teller om FPGA-en svarer (fallende flanke på RX).
static void testGlitch() {
  Serial.println("\n[7] Korte pulser (falsk startbit)");
  Serial.println("En puls kortere enn en halv bitperiode (under ca. 4,3 us) burde helst ignoreres.");
  const uint32_t bredder[] = {1, 2, 3, 4, 5, 6, 8, 10};
  for (uint32_t w : bredder) {
    uint32_t b = 1000000UL / w;     // ett lavt bit med 0xFF har bredde 1/b
    fpgaBegin(b);
    edgeCount = 0;
    attachInterrupt(digitalPinToInterrupt(ESP_RX_PIN), onFallingEdge, FALLING);
    Serial2.write((uint8_t)0xFF);
    Serial2.flush();
    delay(3);
    detachInterrupt(digitalPinToInterrupt(ESP_RX_PIN));
    Serial.printf("  %2u us: %s\n", (unsigned)w,
                  edgeCount ? "FPGA svarte (tolket som tegn)" : "ignorert");
  }
  fpgaBegin(BAUD);
}

// 8: Lang test med tilfeldige data
static void testSoak() {
  Serial.println("\n[8] Langtest: 2000 tilfeldige tegn");
  int ingen = 0, feil = 0;
  for (int i = 0; i < 2000; i++) {
    uint8_t b = (uint8_t)(esp_random() & 0xFF);
    int r = echoByte(b);
    if (r < 0) ingen++;
    else if (r != b) feil++;
    delay(2);
    if (i % 500 == 499) Serial.printf("  %d tegn sendt, %d uten svar, %d feil\n", i + 1, ingen, feil);
  }
  Serial.printf("Ferdig: %d uten svar, %d feil\n", ingen, feil);
}

static void printMenu() {
  Serial.println("\n=== FPGA UART-test ===");
  Serial.println("1  Kobling (nivå på RX-linja)");
  Serial.println("2  Enkelt ekko");
  Serial.println("3  Alle 256 verdier");
  Serial.println("4  Rundturstid");
  Serial.println("5  Tegn tett etter hverandre");
  Serial.println("6  Baudratetoleranse");
  Serial.println("7  Korte pulser (falsk startbit)");
  Serial.println("8  Langtest med tilfeldige data");
  Serial.println("a  Kjør 1 til 6 etter hverandre");
}

void setup() {
  Serial.begin(115200);
  fpgaBegin(BAUD);
  delay(500);
  printMenu();
}

void loop() {
  if (!Serial.available()) return;
  char c = Serial.read();
  switch (c) {
    case '1': testWiring();   break;
    case '2': testBasic();    break;
    case '3': testAllBytes(); break;
    case '4': testLatency();  break;
    case '5': testStream();   break;
    case '6': testBaud();     break;
    case '7': testGlitch();   break;
    case '8': testSoak();     break;
    case 'a':
      testWiring(); testBasic(); testAllBytes();
      testLatency(); testStream(); testBaud();
      Serial.println("\nFerdig.");
      break;
    case '\r': case '\n': case ' ': break;
    default: printMenu();
  }
}
