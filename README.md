# 3GVintage - Progetto di Dependability

Questa repository contiene il progetto **3GVintage**, un e-commerce di abbigliamento vintage
di seconda mano, utilizzato come caso di studio per le attività del progetto di **Dependability**.

---

## 1. Specifiche del progetto

Il sistema è stato sviluppato originariamente per il corso di _Tecnologie Software per il Web_
(A.A. 2023/2024, Università degli Studi di Salerno) ed è documentato nel README della
repository originale:

👉 [README del progetto TSW (SitoTSW)](https://github.com/AnielloG/SitoTSW/blob/main/README.md)

Questa repository riprende quel codice come base su cui svolgere le attività richieste
dal progetto di Software Dependability.

---

## 2. Avvio con Docker (consigliato)

**Prerequisiti:** Docker Desktop con il plugin `docker compose`.

1. Nella root del progetto copia `.env.example` in `.env` e imposta le tre variabili
   `DB_ROOT_PASSWORD`, `DB_USER` e `DB_PASSWORD`. Il file `.env` non va committato.
2. Avvia lo stack (applicazione + MySQL 8.0):
   ```bash
   docker compose up --build -d
   ```
3. Apri [http://localhost:8080](http://localhost:8080).
4. Ferma lo stack con `docker compose down`. I dati restano nel volume `db_data`;
   per cancellarli usa `docker compose down -v`.

Il database viene inizializzato al primo avvio con `db/sito.sql` e `db/dati_demo.sql`.
Lo stato dell'applicazione e del DB si controlla su
[http://localhost:8080/health](http://localhost:8080/health) (200 se tutto funziona, 503 se il DB non risponde).

---

## 3. Avvio manuale (senza Docker)

**Prerequisiti:** JDK 21, Apache Tomcat 9 (il progetto usa `javax.servlet` 4.0), MySQL 8.

1. Crea lo schema `sito` e carica `db/sito.sql` e, se serve, `db/dati_demo.sql`.
2. Il DataSource `jdbc/sito` è definito in `src/main/webapp/META-INF/context.xml`. Le credenziali
   arrivano come proprietà JVM all'avvio di Tomcat (ad esempio nelle VM options dell'IDE):
   ```
   -DDB_HOST=localhost -DDB_USER=<utente> -DDB_PASSWORD=<password>
   ```
3. Genera il WAR con `mvn package`: il file è `target/TSW11.war`. Copialo nella cartella
   `webapps` di Tomcat, oppure fai il deploy dall'IDE.
4. Apri [http://localhost:8080/TSW11/](http://localhost:8080/TSW11/).

---

## 4. Lezioni del corso

| #   | Lezione                                          | Stato                                         | Documento                |
| --- | ------------------------------------------------ | --------------------------------------------- | ------------------------ |
| 1   | Continuous Integration & Continuous Delivery     | Pipeline CI attiva                            | [CICD.md](./CICD.md)     |
| 2a  | Containerizzazione (Docker, Compose)             | In corso                                      | [Docker.md](./Docker.md) |
| 2b  | Orchestrazione (Minikube)                        | Da fare                                       | –                        |
| 3   | Test con JUnit e Mockito                         | Da fare                                       | –                        |
| 4   | Code coverage e mutation testing                 | Da fare                                       | –                        |
| 5   | JML e OpenJML                                    | Da fare                                       | –                        |
| 6   | Microbenchmarking con JMH                        | Da fare                                       | –                        |
| 7   | Analisi di sicurezza del codice in GitHub        | Da fare                                       | –                        |
| 8   | Secret scanning e vulnerability management       | Da fare                                       | –                        |

**Lezione 2a, risultati principali:**
- Il test di resilienza del database (fase 3.3) è stato eseguito sul progetto: con il DB fermato
  l'app risponde con errori, e dopo il riavvio del DB torna a funzionare senza riavviare `web`.
  I dettagli sono in [Docker.md, sezione 6](./Docker.md#6-test-di-resilienza-sul-progetto-mysql).
