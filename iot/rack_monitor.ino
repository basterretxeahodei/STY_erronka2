#include <math.h>
#include <LiquidCrystal.h>

// Inicializar LCD 1602 en pines libres: RS=7, E=6, D4=5, D5=4, D6=3, D7=2
LiquidCrystal lcd(7, 6, 5, 4, 3, 2);

// Pines de los 4 sensores + Buzzer
#define TRIG_PIN 9
#define ECHO_PIN 8
#define TEMP_PIN A0
#define WATER_PIN A1
#define FLAME_PIN A3
#define BUZZER_PIN A5

// Umbrales de alerta
const int UMBRAL_PUERTA_CERRADA = 12;   // cm para detectar puerta cerrada
const float TEMP_ALERTA_C = 32.0;       // Grados C maximos
const int UMBRAL_AGUA = 150;            // Nivel analogico para detectar fuga de agua
const int UMBRAL_FUEGO = 850;           // Por debajo de 850 salta alerta de llama

void setup() {
  Serial.begin(9600);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  pinMode(FLAME_PIN, INPUT_PULLUP);
  pinMode(BUZZER_PIN, OUTPUT);

  // Arrancar pantalla LCD
  lcd.begin(16, 2);
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print("MONITOR RACK OK");
  lcd.setCursor(0, 1);
  lcd.print("Iniciando...");
  delay(1500);
  lcd.clear();
}

float leerTemperaturaC() {
  int lectura = analogRead(TEMP_PIN);
  if (lectura == 0 || lectura == 1023) return -999.0;

  // Formula calibrada para modulo KY-013 clon
  double resistencia = 10000.0 * ((1024.0 / (1024.0 - lectura)) - 1.0);
  double tempK = 1.0 / (0.001129148 + (0.000234125 * log(resistencia / 10.0)) + (0.0000000876741 * pow(log(resistencia / 10.0), 3)));
  return tempK - 273.15;
}

// SONIDO 1: Sirena rapida aguda para FUEGO
void sonarAlarmaFuego() {
  for (int i = 0; i < 4; i++) {
    tone(BUZZER_PIN, 2300);
    delay(70);
    tone(BUZZER_PIN, 1400);
    delay(70);
  }
  noTone(BUZZER_PIN);
}

// SONIDO 2: Doble pitido grave pausado para TEMPERATURA ALTA
void sonarAlarmaCalor() {
  tone(BUZZER_PIN, 550);
  delay(140);
  noTone(BUZZER_PIN);
  delay(90);
  tone(BUZZER_PIN, 550);
  delay(140);
  noTone(BUZZER_PIN);
}

// SONIDO 3: Melodia ascendente tipo sonar para FUGA DE AGUA
void sonarAlarmaAgua() {
  tone(BUZZER_PIN, 800);
  delay(100);
  tone(BUZZER_PIN, 1150);
  delay(100);
  tone(BUZZER_PIN, 1600);
  delay(140);
  noTone(BUZZER_PIN);
}

void loop() {
  // 1. Sensor de Puerta (Ultrasonico HC-SR04)
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  long duracion = pulseIn(ECHO_PIN, HIGH, 30000);
  int distancia = (duracion == 0) ? 999 : (duracion * 0.034 / 2);
  bool puertaAbierta = !(distancia > 0 && distancia <= UMBRAL_PUERTA_CERRADA);

  // 2. Sensor de Temperatura (KY-013)
  float tempC = leerTemperaturaC();

  // 3. Sensor de Agua / Fugas (Water Level)
  int nivelAgua = analogRead(WATER_PIN);
  bool hayAgua = (nivelAgua > UMBRAL_AGUA);

  // 4. Sensor de Llama (Flame IR en A3)
  int valorFuego = analogRead(FLAME_PIN);
  bool hayFuego = (valorFuego < UMBRAL_FUEGO);

  // --- Actualizar pantalla LCD 1602 ---
  // Fila 0 (arriba): Temperatura y Puerta (16 caracteres exactos)
  lcd.setCursor(0, 0);
  lcd.print("T:");
  lcd.print(tempC, 1);
  lcd.print("C ");
  lcd.print(puertaAbierta ? "P:ABIERT" : "P:CERRAD");

  // Fila 1 (abajo): Alertas activas o estado OK
  lcd.setCursor(0, 1);
  if (hayFuego) {
    lcd.print("ALERTA: FUEGO!  ");
  } else if (tempC >= TEMP_ALERTA_C) {
    lcd.print("ALERTA: CALOR!  ");
  } else if (hayAgua) {
    lcd.print("ALERTA: AGUA!   ");
  } else {
    lcd.print("Agua:OK Fuego:OK");
  }

  // --- Mostrar tambien en Serial Monitor ---
  Serial.print("Puerta: ");
  Serial.print(puertaAbierta ? "ABIERTA" : "CERRADA");
  Serial.print(" | Temp: ");
  Serial.print(tempC, 1);
  Serial.print(" C | Agua: ");
  Serial.print(hayAgua ? "FUGA!" : "OK");
  Serial.print(" | Fuego: ");
  Serial.print(hayFuego ? "LLAMA!" : "OK");
  Serial.print(" (");
  Serial.print(valorFuego);
  Serial.println(")");

  // --- Activar sonidos segun prioridad ---
  if (hayFuego || tempC >= TEMP_ALERTA_C || hayAgua) {
    if (hayFuego) sonarAlarmaFuego();
    if (tempC >= TEMP_ALERTA_C) sonarAlarmaCalor();
    if (hayAgua) sonarAlarmaAgua();
  } else {
    noTone(BUZZER_PIN);
    delay(450);
  }
}