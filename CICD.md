# Pipeline di Continuous Integration & Continuous Delivery (CI/CD)

## 1. Panoramica

Questo documento descrive la pipeline automatizzata di CI/CD configurata per l'applicazione web **3GVintage (`TSW11`)** tramite GitHub Actions (`.github/workflows/ci.yml`). Dal punto di vista della **Software Dependability**, l'attuale configurazione copre la fase di **Continuous Integration (CI)** e la generazione di artefatti pronti per il rilascio, garantendo la riproducibilità delle build, la verifica automatica della compilazione, l'integrità dello schema del database, la protezione delle credenziali e l'isolamento dell'ambiente di esecuzione ad ogni modifica del codice.

---

## 2. Regole di Attivazione e Sicurezza

- **Trigger (`on`):** Il workflow viene eseguito automaticamente ad ogni `push` e `pull_request` diretti verso il branch `main`. Questo impedisce che modifiche non compilabili o regressioni vengano integrate nel branch principale.
- **Principio del Minimo Privilegio (`permissions`):** I permessi del `GITHUB_TOKEN` sono limitati a `contents: read`, fornendo al runner esclusivamente l'accesso in lettura necessario per scaricare il codice sorgente.
- **Secrets Isolation (`secrets`):** Nessuna password o credenziale è salvata in chiaro nel repository o nel workflow. La password del database è archiviata nei **GitHub Repository Secrets** (`DB_PASSWORD`) e iniettata a runtime tramite `${{ secrets.DB_PASSWORD }}`, venendo automaticamente mascherata nei log di esecuzione.

---

## 3. Architettura e Fasi della Pipeline

Il workflow esegue il job (`build-and-test`) all'interno di una macchina virtuale effimera e pulita **`ubuntu-latest`**, eliminando il problema del _"funziona sulla mia macchina"_.

1. **Checkout del codice (`actions/checkout@v5`):** Clona l'esatto snapshot del commit oggetto di verifica.
2. **Configurazione dell'ambiente Java (`actions/setup-java@v4`):** Installa **Eclipse Temurin JDK 21**, allineandosi al target `<maven.compiler.release>21</maven.compiler.release>` definito nel `pom.xml`.
3. **Caching delle dipendenze Maven (`actions/cache@v4`):** Salva in cache la directory locale `~/.m2` associandola all'hash del file `pom.xml`, riducendo i tempi di build e la dipendenza da download esterni ripetuti.
4. **Servizio Database e Verifica dello Schema SQL:**
   - Avvia un container di servizio isolato **MySQL 8.0** inizializzato con `${{ secrets.DB_PASSWORD }}` (`MYSQL_ROOT_PASSWORD`) e dotato di health check (`mysqladmin ping`) per attendere la completa disponibilità del demone prima di avviare gli step successivi.
   - Esegue gli script `db/sito.sql` e `db/dati_demo.sql` sull'istanza MySQL attiva (autenticandosi tramite la variabile d'ambiente `MYSQL_PWD` valorizzata con `${{ secrets.DB_PASSWORD }}`) per validare la sintassi SQL, i vincoli di integrità e il caricamento dei dati iniziali prima della build.
5. **Compilazione e predisposizione ai test (`mvn clean test`):** Compila da zero i sorgenti (`src/main/java`) ed esegue il ciclo di test Maven; lo step è già predisposto per eseguire automaticamente le suite di test che verranno aggiunte in `src/test`, bloccando immediatamente la pipeline in caso di errori di compilazione o fallimenti.
6. **Creazione del pacchetto (`mvn package -DskipTests`):** Genera l'archivio web distribuibile (`target/TSW11.war`).
7. **Conservazione dell'artefatto (`actions/upload-artifact@v4`):** Carica il pacchetto immutabile `TSW11-<commit-sha>.war` solo in caso di successo di tutti gli step precedenti, mantenendo la tracciabilità della build per 30 giorni.

---

## 4. Garanzie di Software Dependability

- **Riproducibilità:** L'uso standardizzato di JDK 21, il pinning delle versioni principali delle GitHub Actions (`@v4`/`@v5`) e il controllo delle dipendenze Maven assicurano build identiche su qualsiasi macchina.
- **Feedback Rapido:** Ogni commit attiva automaticamente compilazione e validazione del database, fornendo un riscontro immediato sulla buona formazione della build.
- **Qualità del codice (in evoluzione):** Allo stato attuale la pipeline verifica la compilabilità e l'integrità dello schema SQL, ma non esegue ancora test unitari né analisi statica, pertanto non garantisce ancora la correttezza funzionale del codice. Test automatizzati e strumenti di analisi statica verranno introdotti nelle fasi successive del progetto e integrati nel workflow.
- **Immutabilità e Tracciabilità:** Ogni esecuzione riuscita produce un artefatto `.war` univoco legato allo SHA del commit Git, pronto per il deploy senza necessità di ricompilazione.
- **Isolamento dei Segreti:** Tutte le credenziali di accesso al database sono gestite tramite **GitHub Secrets** (`${{ secrets.DB_PASSWORD }}`), evitando qualsiasi esposizione di password in chiaro nel codice sorgente, nei file YAML o nei log della CI.
