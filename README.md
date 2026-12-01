# MonsterHotel

Sources du jeu navigateur et du serveur PostgreSQL. Le client Heaps et le moteur de simulation sont ?crits en Haxe. Node.js sert le jeu et son API.

## Construction au d?ploiement

Depuis la racine du checkout, le serveur de d?ploiement ex?cute les commandes suivantes ? chaque nouvelle r?vision.

```sh
npm ci --omit=dev
npm run build
npm run katal:migrate
```

La commande `katal:migrate` utilise uniquement `DATABASE_URL`. Après le build, elle applique les migrations PostgreSQL en attente et quitte. Le déploiement doit attendre son succès avant de démarrer la nouvelle version. Une seconde exécution vérifie les migrations déjà appliquées.

Le build requiert Node.js 22.15 ou sup?rieur, PowerShell (Windows PowerShell sur Windows, `pwsh` sur Linux) et la toolchain du projet pour le syst?me du runner. Provisionner son r?pertoire dans `.tools/` ou d?finir `MH_TOOLS_DIR` avec un chemin absolu. Il contient :

- `haxe/` avec Haxe 4.3.7, haxelib et son dossier `std/`.
- `neko/` avec Neko 2.3.0 et `hashlink/` avec HashLink 1.16.0, ses biblioth?ques natives et le d?codeur Vorbis.
- `haxelib_repo/` avec Heaps 2.1.0, format 3.8.0, castle 1.6.1, hlsdl et hlopenal 1.16.0 install?s avec haxelib et s?lectionn?s dans ce d?p?t local.

Le build compile le JavaScript du jeu et de la simulation, construit le paquet de ressources depuis `res/`, g?n?re les sons de secours et assemble `public/` et `dist/`. Ces deux sorties sont ignor?es par Git. Construire dans le nouveau checkout avant de basculer le service. Pour le runtime seul, conserver ces deux dossiers, les manifestes npm et les d?pendances de production.

## D?marrage

Configurer les variables de [.env.example](.env.example) dans l?environnement du service. D?finir `DATABASE_URL`, `MH_ORIGIN` (origine HTTPS exacte, sans barre finale), `NODE_ENV=production` et `TZ=UTC`. Le compte PostgreSQL doit pouvoir appliquer les migrations. Lancer `npm start`, configurer le proxy HTTPS vers le port du service (par d?faut 127.0.0.1:3000) et v?rifier `GET /api/health`. Sauvegarder la base avant toute mise ? jour.

Le [guide web](README-web.md) d?crit le d?veloppement et les tests sur Windows. Les [cr?dits](CREDITS.md) d?taillent la provenance du jeu et de ses composants.
