# MonsterHotel navigateur et serveur

Le client Haxe/Heaps se compile en JavaScript/WebGL et utilise le même `Game` et le même `Solver` que la version HashLink. Le backend autonome compile ce solveur pour Node.js et conserve les hôtels dans PostgreSQL. Les comptes de cette version sont propres à MonsterHotel ; aucune API ou identité Eternaltwin n'est supposée.

## Jouer localement sous Windows

Prérequis : toolchain Haxe 4.3.7, Heaps 2.1.0 et HashLink 1.16.0 du projet dans `.tools`, Node.js 22.15 ou ultérieur. Depuis la racine :

```powershell
npm.cmd ci
npm.cmd run dev
```

Ouvrir <http://127.0.0.1:3000>, créer un compte, puis jouer. La commande démarre un PostgreSQL de développement sur l'interface locale ; les comptes et sauvegardes restent dans `out/dev-postgres` après l'arrêt. Ctrl+C arrête les processus de cette commande. Les ports se configurent avec `MH_PORT` et `MH_PG_PORT`. Le mot de passe PostgreSQL du lanceur est exclusivement une configuration de développement locale.

Deux sessions navigateur séparées permettent de créer deux comptes, ajouter l'identifiant affiché dans **Amis**, accepter la demande, visiter et envoyer un cadeau. Les cadeaux de ce service sont débités chez l'expéditeur et crédités une seule fois chez le destinataire. Ce choix diffère des anciens cadeaux promotionnels gratuits de la plateforme Motion Twin ; aucune politique gratuite non bornée n'est reproduite.

`?offline=1` ouvre une démonstration indépendante avec stockage local au navigateur. Elle n'importe pas et ne remplace pas un hôtel serveur. Les sauvegardes personnelles `cm2.sav` ne sont pas utilisées par le serveur.

## Vérifier

```powershell
npm.cmd run build:server
npm.cmd run test:backend
npm.cmd run test:web
npm.cmd run test:experience
npm.cmd run test:localization
npm.cmd run test:package
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/TestWebLayout.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/TestClient.ps1 -TestMain GameplayRegression
```

Pour installer les moteurs de test dans le projet, définir `PLAYWRIGHT_BROWSERS_PATH` à `.tools/playwright`, puis exécuter `npm.cmd exec -- playwright install chromium firefox webkit`. `MH_BROWSER=firefox` ou `webkit` choisit le moteur de la recette web. `test:web` produit dans `out/web/` un build avec observations `webtest` pour lire les positions et émettre les commandes du test. La galerie web nécessite d'abord ce build de test et crée uniquement des comptes et bases isolés sous `out/`. `test:package` lance la livraison dans un dossier temporaire avec PostgreSQL et les seules dépendances npm de production. Chromium y ouvre un hôtel connecté après avoir créé un compte et vérifie l'absence des observations `webtest`.

La recette ne remplace pas une vérification sur appareils physiques. Le WebKit Windows utilisé ici ne décode même pas un WAV synthétique indépendant du jeu ; cette limite est consignée séparément des tests visuels et des parcours qui passent.

`test:experience` vérifie le tutoriel en portrait, le glisser tactile d'un client et d'une chambre, les menus verrouillés/déverrouillés et la reprise après refus d'un début de tutoriel. `test:localization` contrôle que les traductions restent des chaînes primitives sous JavaScript, l'interpréteur et HashLink. Après des changements de source, arrêter puis relancer `npm.cmd run dev` et recharger la page : ce lanceur compile au démarrage, sans rechargement automatique du code serveur.

## Construire et lancer la livraison

Sur le poste Windows de build, installer les versions indiquées plus haut dans `.tools/`, puis exécuter depuis la racine du monorepo.

```powershell
npm.cmd ci
npm.cmd run build
```

- `public/` contient le client JavaScript/WebGL, la page, les styles, le PAK Heaps et les WAV de secours. Le build de livraison désactive les observations `webtest`.
- `dist/` contient le serveur Node, le solveur Haxe compilé, les données CastleDB et les migrations SQL.

Ces deux dossiers sont générés à chaque livraison. Garder les fichiers propres à l'hébergement et les secrets dans un dossier séparé. Le script arrête la reconstruction s'il trouve dans ces dossiers un lien, un fichier ajouté manuellement ou une arborescence sans manifeste de livraison.

Pour déployer, transférer `public/`, `dist/`, `package.json` et `package-lock.json` à la racine du même dossier. Seuls Node.js 22.15 ou ultérieur et un PostgreSQL accessible sont requis au runtime. La livraison utilise PostgreSQL pour les sessions et les sauvegardes. Redis n'est pas requis.

```sh
npm ci --omit=dev
npm start
```

Définir les variables de `.env.example` dans l'environnement avant `npm start`. Le processus sert le client et l'API sur le même port. En production, configurer `NODE_ENV=production`, l'origine publique HTTPS dans `MH_ORIGIN` et un proxy inverse qui transmet au processus Node les requêtes sur ce domaine. Utiliser le même fuseau **UTC** pour toutes les instances, un compte SQL dédié, un stockage persistant et des sauvegardes de base testées. La limitation d'authentification est locale à chaque processus et s'appuie sur l'adresse socket. Vérifier la disponibilité avec `GET /api/health`.

## Contrat et données

- HTTP et client servis sur la même origine ; pas de CORS permissif. Session opaque dans un cookie `HttpOnly`, `SameSite=Strict`, `Secure` en HTTPS, jeton CSRF et vérification `Origin` pour les écritures. Mots de passe hachés avec scrypt et sel aléatoire ; aucune identité transmise dans un snapshot n'autorise une mutation.
- `GET /api/session`, `GET /api/hotel`, `POST /api/commands`. Une intention contient `requestId`, `revision` et `command: {tag,args}`. Les enums passent par le registre explicite `{$enum,tag,args}` ; aucun désérialiseur de classes Haxe n'est exposé sur HTTP. Le serveur choisit l'heure et l'état de départ.
- Demande/acceptation d'amitié, lecture de l'hôtel d'un ami, collecte d'amour avec délai historique, cadeaux et réception : `/api/friends`, `/api/friends/request`, `/api/friends/accept`, `/api/friends/:id/hotel`, `/api/friends/:id/love`, `/api/gifts`, `/api/gifts/:id/claim`. Une visite ne modifie pas la révision du propriétaire.
- Les commandes financières et cadeaux utilisent transactions, verrous et journal d'idempotence. Une réponse perdue se reprend avec le même identifiant. Le navigateur conserve la requête en attente dans `sessionStorage` avant son envoi et la rejoue lors de la synchronisation/recharge de l'onglet. Un conflit entre onglets exige une synchronisation ; aucune fusion arbitraire de snapshots.
- Contrat HTTP **1**, données **44**. Les réponses et clients vérifient ces versions. Les nouveaux monstres sont ajoutés à la fin de l'enum existant. Les sauvegardes 43 migrent sans transformation de champs ; une version future est refusée. Les migrations SQL ordonnées et leurs empreintes sont vérifiées sous verrou ; une migration inconnue bloque le démarrage.
- Le build génère 81 variantes PCM/WAV dans le dossier `audio/` du client avec le décodeur HashLink épinglé. Elles représentent environ 118 Mo au total et se chargent à la demande si le navigateur ne prend pas en charge Vorbis. Le PAK initial représente environ 24 Mo.

L'intégration Eternaltwin, le dépôt distant, le domaine, les paramètres d'hébergement et la stratégie d'identité relèvent du mainteneur. Les commandes internes, de triche, les messages arbitraires et les attestations de récompenses mobiles ne sont pas accessibles aux clients HTTP.
