# Containerizzazione – 3GVintage (Lab 2a)

## 1. File realizzati

I file sono nel repo: `Dockerfile`, `docker-compose.yml`, `.env.example`.

- **Dockerfile:** build del WAR con Maven (JDK 21) in uno stage separato, poi immagine `tomcat:9.0-jdk21`. Il WAR `TSW11` è pubblicato come applicazione principale. Tomcat 9 è scelto perché il `pom.xml` usa `javax.servlet-api` 4.0.1.
- **docker-compose.yml:** servizio `web` (applicazione) e `db` (MySQL 8.0), volume nominato `db_data`, schema e dati demo caricati al primo avvio, healthcheck su entrambi, `restart: on-failure`. `web` parte solo quando `db` è `healthy`.
- **.env.example:** modello di `DB_ROOT_PASSWORD`, `DB_USER`, `DB_PASSWORD`. Il file `.env` reale è escluso da git.

## 2. Anti-pattern evitati

- **Nessun segreto nei file:** le credenziali arrivano da `.env`, escluso da git.
- **Nessun tag `latest`:** immagini fissate a versione (`tomcat:9.0-jdk21`, `mysql:8.0`, `maven:3.9-eclipse-temurin-21`).
- **`COPY` al posto di `ADD`:** il WAR viene copiato esplicitamente.
- **Non come root:** Tomcat gira come utente dedicato `tomcatapp`, verificato nel container.
- **Build multi-stage:** l'immagine finale non contiene Maven né i sorgenti.
- **Dipendenze prima dei sorgenti:** il layer delle dipendenze resta in cache finché cambia solo il codice.
- **Avvio ordinato:** `depends_on` con `condition: service_healthy`, non solo l'ordine di avvio.

## 3. Audit del workflow di riferimento (SorrentoMarina)

1. **Trigger:** `workflow_run` sul workflow "CI/CD Pipeline", solo quando finisce (`completed`) su `main`, e solo se la CI è riuscita (`conclusion == 'success'`). Si può lanciare anche a mano (`workflow_dispatch`).
2. **Segreti:** `DOCKER_USERNAME` e `DOCKER_PASSWORD` sono nei GitHub Secrets e passati a `docker/login-action`. Nel file non compare nessun valore.
3. **Piattaforme:** `linux/amd64` e `linux/arm64`. Così l'immagine gira sia su server Intel/AMD sia su ARM (Apple Silicon, cloud ARM).
4. **Cache:** `cache-from` e `cache-to` con `type=gha` salvano i layer Docker nella cache di GitHub Actions, con `mode=max`. A parte, Maven usa `actions/cache` su `~/.m2`, con chiave basata sull'hash del `pom.xml`.
5. **Tag:** `docker/metadata-action` genera due tag fissi, `latest` e `jakarta-ee10`. Non derivano dal commit o dalla versione, quindi ogni build successiva sovrascrive `latest`.

## 4. Password nei log (risolto)

**Problema:** Tomcat stampa all'avvio tutti gli argomenti della JVM. Prima le credenziali arrivavano come proprietà di sistema (`CATALINA_OPTS="-Ddb.password=..."`), quindi la password compariva in chiaro in `docker compose logs web`.

**Soluzione (approvata dal docente):** le credenziali arrivano come variabili d'ambiente (`DB_HOST`, `DB_USER`, `DB_PASSWORD`).
- Nel `Dockerfile` è attivo `EnvironmentPropertySource` di Tomcat (in `conf/catalina.properties`). I segnaposto `${DB_USER}`, `${DB_PASSWORD}` e `${DB_HOST:-localhost}` del `context.xml` vengono quindi risolti dalle variabili d'ambiente.
- `docker-compose.yml` passa le variabili prese da `.env`. `CATALINA_OPTS` non contiene più segreti.
- `Database.java` e la definizione del DataSource non cambiano.

**Rischio residuo:** le variabili d'ambiente restano visibili con `docker inspect`, ma solo a chi ha accesso al demone Docker della macchina. Per un ambiente di produzione si userebbero i Docker secrets (file montati) o i Secret di Kubernetes.

## 4.1 Healthcheck applicativo (`/health`)

Prima l'healthcheck chiamava `http://localhost:8080/`. Quella pagina (`Home.jsp`) lato server non usa il DB: verificava solo che Tomcat rispondesse, e il container restava `healthy` anche con MySQL spento.

Ora l'healthcheck (nel `Dockerfile` e in `docker-compose.yml`) chiama `/health`, servito da `Control/HealthControl.java`:
- prende una connessione dal DataSource ed esegue `SELECT 1` (timeout 2 s);
- risponde **200** `{"status":"UP","db":"UP"}` se tutto funziona;
- risponde **503** `{"status":"DOWN","db":"DOWN"}` se il DB non risponde. Il dettaglio dell'errore va solo nel log, non nella risposta.

`curl -f` fallisce sul 503, quindi dopo 3 controlli falliti (30 s l'uno) il container `web` diventa `unhealthy`.

**Nota:** in Docker Compose lo stato `unhealthy` non fa riavviare il container, lo segnala soltanto. In Kubernetes (Lab 2b) `/health` è adatto come *readiness probe*. La *liveness probe* non deve dipendere dal DB, altrimenti una caduta del DB fa riavviare tutti i pod senza motivo.

## 5. Verifica del repo di riferimento SorrentoMarina

- **Dockerfile:** tag esplicito (`tomcat:jre25-temurin-noble`), `COPY` e nessun `apt-get upgrade`. Anti-pattern presente: nessun `USER`, quindi il container gira come root. Il WAR è compilato fuori dal container, quindi il build non è riproducibile da solo.
- **docker-compose.yml:** contiene solo il servizio applicativo, con SQLite. Mancano i servizi `web` e `db` della fase 3, quindi `docker compose logs web` e `docker compose stop db` non funzionano. Su Windows il volume `/tmp/sorrentodb.sqlite` crea una cartella al posto del file, e SQLite non si apre.
- **Prova di guasto (adattata):** con il file SQLite spostato, le richieste funzionano finché il pool mantiene le connessioni aperte. Dopo un riavvio compaiono errori `no such table`. Ripristinato il file, l'app non si riconnette da sola: serve un riavvio. Lo schema del repo (`schema.sql`) non viene applicato automaticamente e va caricato a mano.
- **Confronto con il docente:** il mancato recupero dopo il down è un comportamento atteso. SorrentoMarina usa SQLite, un file locale e non un server, quindi non c'è un servizio DB da riavviare a cui riconnettersi come con MySQL.

## 6. Test di resilienza sul progetto (MySQL)

Eseguito con i comandi della fase 3.3 dalla root del progetto:

- DB fermato (`docker compose stop db`): HTTP 302 e errori di connessione nei log.
- DB riavviato (`docker compose start db`): HTTP 200 senza riavviare `web`, zero errori SQL. La riconnessione è automatica.
- `docker compose down` e `docker compose up -d`: 24 prodotti ancora presenti, quindi i dati sono nel volume `db_data`.

Ripetuto dopo le modifiche delle sezioni 4 e 4.1:

- Avvio: `web` diventa `healthy`, `/health` risponde 200 `{"status":"UP","db":"UP"}`. La password di `.env` compare 0 volte in `docker compose logs web`.
- `docker compose stop db`: `/health` risponde 503 `{"status":"DOWN","db":"DOWN"}` e dopo circa 80 s `web` diventa `unhealthy`. Nei log c'è il warning con la causa (`UnknownHostException: db`). Subito dopo lo stop la prima risposta può arrivare dopo vari secondi, perché la risoluzione DNS di `db` va in attesa. Il timeout di 5 s dell'healthcheck conta comunque come controllo fallito.
- `docker compose start db`: dopo circa 15 s `/health` torna 200 e `web` torna `healthy`, senza riavviare il container.

## 7. Stato e verifiche

- **Pubblicazione:** il workflow `docker-build.yml` ha pubblicato `aniellog/3gvintage` su Docker Hub dopo una CI riuscita su `main`. Le credenziali sono nei segreti GitHub.
- **Tutorial Docker "Run an app"** (fase 2.1): da annotare quando completato.
- **Verifica di un collega:** avvio da zero, test della sezione 6, prova della sezione 5, immagine su Docker Hub, assenza di `.env` e `secrets/` nel repo.
- **Password nei log (sezione 4):** risolto con le variabili d'ambiente.
- **Healthcheck (sezione 4.1):** ora verifica anche il DB tramite `/health`.
