# Changelog

## 1.18.1

### Fixed
- Télécommande de l'iPhone, centre de contrôle et écran verrouillé : le direct, les films et les séries lus par VLC
  y affichent leur titre, le programme ou l'épisode, leur vignette et leur progression, avec lecture, pause, ±10 s
  et déplacement dans la vidéo.
- Synchro audio avec VLC (HomePod, AirPlay, Bluetooth) : la latence de la sortie au-delà de 1 s, que VLC ignore, est
  compensée, et une latence annoncée ou modifiée après le début de la lecture est prise en compte.

### Added
- Réglages › Lecture (iPhone, iPad, Apple TV) : la latence annoncée par la sortie audio à la dernière lecture avec
  VLC, et la correction automatique appliquée.

## 1.18.0

### Changed
- Apple TV, Films et Séries : les listes passent dans une colonne à gauche des affiches, comme dans Direct, à la
  place du bandeau de catégories au-dessus de la grille.

### Fixed
- Apple TV, Films : une liste choisie, la flèche bas restait bloquée sur le bandeau de catégories et n'atteignait
  pas les affiches.

## 1.17.2

### Fixed
- Avertissements de compilation : la détection du gel des directs lit les statistiques de VLC par `statistics`
  au lieu des compteurs dépréciés.

## 1.17.1

### Fixed
- Direct : une chaîne mise en pause que le serveur coupe ne repart plus toute seule ; elle se rouvre à la reprise, et
  la détection du gel fonctionne de nouveau ensuite.
- Direct : une chaîne lente à s'ouvrir a 25 s avant d'être relancée (10 s une fois qu'elle a joué), au lieu d'être
  relancée en boucle puis affichée en erreur.
- Direct : le gel se juge aussi aux images affichées et au son décodé, pour les flux dont l'horloge n'avance pas ;
  plus de relance au retour au premier plan.
- Recherche (iPhone, iPad) : le clavier sort à coup sûr à l'ouverture du champ, seule la barre s'anime, et le bouton
  de fermeture est annoncé « Fermer la recherche » par VoiceOver.

## 1.17.0

### Changed
- iPhone (Duo compris) et iPad : la recherche de Films, Séries, Direct et des filtres passe par un bouton loupe dans
  la barre du haut. Il ouvre le champ en bas de l'écran, au-dessus du clavier, avec un bouton de fermeture, comme
  les apps du système. Le champ reste affiché pendant une recherche, clavier rangé ; il se ferme avec ce bouton ou
  quand le clavier part sans rien de saisi. Remplace le champ à tirer vers le bas (iPhone) et le champ toujours
  affiché sous la barre (iPad). Mac : inchangé.

### Fixed
- Direct (iPhone, iPad, Apple TV) : une chaîne qui se fige se relance d'elle-même. Sans image qui avance pendant
  10 s, ou si le flux s'arrête ou tombe en erreur après avoir joué, la chaîne est rouverte (5 fois de suite au plus
  avant d'afficher l'erreur) ; le chargement s'affiche dès 3 s de gel.
- CI : retrait de l'action d'ouverture d'onglet de l'Accueil, inutilisée depuis la suppression des raccourcis
  (échec de l'analyse de code mort).

## 1.16.5

### Fixed
- iPhone (Duo compris) : la recherche de Films, Séries et Direct est de nouveau cachée au-dessus de la liste et
  apparaît en la tirant vers le bas ; elle reste affichée pendant une recherche. La 1.16.0 ne suffisait pas : le
  champ du système restait visible depuis que les titres sont dans le contenu. iPad et Mac : inchangé, toujours
  affichée.

## 1.16.4

### Fixed
- Accueil (iPhone, iPhone Duo, iPad, Mac) : plus de raccourcis Films, Séries, Direct et Ma liste sous l'en-tête,
  qui répétaient la barre d'onglets ou la barre latérale (Ma liste garde sa rangée).

## 1.16.3

### Fixed
- Séries : l'épisode suivant ne se lance plus au milieu d'un épisode quand le serveur coupe le flux en cours de
  lecture. Le lecteur ne passe à la suite qu'à moins d'une minute de la fin ; sinon il reprend là où le flux s'est
  arrêté (jusqu'à trois fois de suite), puis affiche « Le flux a été interrompu. ».

## 1.16.2

### Fixed
- Stalker : les films et séries ne s'arrêtent plus aux 280 premiers (20 pages). Comme sur Android, jusqu'à 400 pages
  (environ 5 600 titres par type), demandées 4 à la fois pour que le chargement reste rapide.

## 1.16.1

### Fixed
- Listes masquées : « Tout » et la recherche ne montrent plus leurs éléments (ex. films italiens dans « Tout » avec
  la liste des films italiens masquée). Un flux que le fournisseur liste une fois par liste n'est plus gardé qu'une
  fois, avec toutes ses listes : il est masqué dès que l'une d'elles l'est.

## 1.16.0

### Changed
- Barre d'onglets, barre latérale (iPad, iPhone Duo, Mac) et raccourcis de l'Accueil : des symboles nets (maison,
  film, écran, télévision, engrenage) à la place des logos-constellation, illisibles à cette taille.
- Logos de section à côté des titres : traits deux fois plus épais, sans les petites étoiles de fond.

### Fixed
- iPhone : la recherche de Films, Séries et Direct se cache de nouveau sous la barre et apparaît en tirant la
  liste vers le bas ; elle reste affichée sur iPad.

## 1.15.0

### Added
- Accueil : en-tête avec l'icône et le nom Zaptiva, sur le ciel de nuit de l'icône, sur toutes les plateformes.
- Accueil (iPhone, iPad, Mac) : raccourcis Films, Séries et Direct (avec leur logo) et Ma liste sous l'en-tête.

### Fixed
- Listes masquées : leurs titres ne reviennent plus par « Reprendre » (Accueil, Films et Séries › Tout), même avant
  le chargement des listes.
- Accueil : tirer pour rafraîchir n'affiche plus l'erreur « annulé ».
- iPhone et iPad (dont iPhone Duo) : la recherche de Films, Séries et Direct est de nouveau un champ sous la
  barre, et non plus une loupe affichée deux fois.
- iPhone en portrait : le ciel de nuit est calé à droite, la lune et la constellation Lecture ne sortent plus de
  l'écran.

## 1.14.0

### Added
- Un logo par section (Accueil, Films, Séries, Direct, Réglages), dans le style de l'icône : une constellation dans
  le ciel de nuit de son écran. Il remplace les symboles dans la barre d'onglets (iPhone, iPad, Mac) et précède le
  titre de chaque écran.
- Films, Séries, Direct et Réglages : le ciel de nuit de l'icône (étoiles, constellation Lecture, lune, collines) en
  haut de l'écran, fondu dans le fond de l'app, Apple TV comprise.
- Direct : point rouge et heure à côté du titre.

### Changed
- iPhone, iPad et Mac : le titre de Films, Séries, Direct et Réglages est affiché dans l'écran, avec son logo, et non
  plus dans la barre de navigation.

## 1.13.0

### Fixed
- Apple TV : Réglages › À propos était hors d'atteinte, la télécommande ne descendait pas jusque-là. Ses lignes
  (version, liens, mentions) peuvent maintenant prendre le focus, et les mentions forment une ligne au lieu du
  pied de section, que l'Apple TV ne fait pas défiler.

### Added
- Réglages › À propos : logos de TVmaze et de VLC à côté de leurs mentions, comme celui de TMDB.

## 1.12.1

### Fixed
- Mac : l'app s'appelait encore « IPTV » dans le Finder, le Dock et Launchpad, qui affichent le nom du fichier de
  l'app et pas son nom d'affichage. Elle s'appelle désormais Zaptiva.app (archive de la release : `zaptiva-…-macos.zip`).
  Sur un Mac où IPTV.app est déjà installée, la nouvelle version s'installe à côté : supprimer l'ancienne, les réglages
  et les fournisseurs sont conservés.

## 1.12.0

### Added
- Réglages › À propos : logo officiel de TMDB à côté de la mention « This product uses the TMDB API… », comme le
  demandent les conditions de TMDB.

## 1.11.3

### Fixed
- Apple TV : le Top Shelf (Reprendre au-dessus des apps) restait vide depuis la 1.9. L'app y écrivait sa liste dans
  Application Support de l'App Group, où tvOS refuse l'écriture ; elle l'écrit désormais dans Caches, à côté des
  affiches, et la réécrit à chaque lancement.

## 1.11.2

### Fixed
- Apple TV : films et séries refusaient de se lire (« VLC n'a pas pu ouvrir ce flux », adresse sans mot de passe).
  Depuis la 1.10, les mots de passe des fournisseurs quittaient la liste synchronisée par iCloud pour le seul
  trousseau iCloud, qui n'arrive pas sur l'Apple TV. Ils retournent dans la liste synchronisée (le trousseau en
  garde une copie sur chaque appareil) : l'iPhone, l'iPad ou le Mac qui les a encore les y remet à son prochain
  lancement, et l'Apple TV les reçoit.
- Clé TMDB : de nouveau synchronisée avec les autres réglages ; celle que la 1.10 avait mise dans le trousseau
  retourne dans les réglages synchronisés.

## 1.11.1

### Fixed
- Réglages › À propos et politique de confidentialité : liens vers le dépôt renommé juju35/iptv-apple.

## 1.11.0

### Changed
- L'app s'appelle désormais **Zaptiva** (nom sous l'icône, barre des menus du Mac, Top Shelf, textes de l'app,
  autorisation du réseau local, README, politique de confidentialité et notes pour la revue) : « IPTV » seul était
  trop générique pour l'App Store. Le dépôt, l'identifiant de l'app (`me.jstephan.iptv`) et les noms de cibles et de
  produit des builds ne changent pas, pour garder les données iCloud et le trousseau.

## 1.10.0

### Added
- Démo : « Essayer la démo » sur l'écran d'accueil montre les chaînes, films et séries fictifs du mode
  captures d'écran, sans abonnement (pour essayer l'app et pour la revue de l'App Store) ; chaque titre lit le flux
  HLS d'exemple public d'Apple. Rien n'est enregistré ; la démo se termine en ajoutant un fournisseur, en
  supprimant le sien, avec Réglages › Fournisseurs › « Quitter la démo », ou dès que les fournisseurs arrivent
  d'iCloud.
- Réglages › À propos : version, politique de confidentialité ([PRIVACY.md](PRIVACY.md)), code source et
  licences, mentions de TMDB, TVmaze et VLCKit, et rappel que l'app ne fournit aucun contenu (aussi sur l'écran
  d'accueil).
- Manifestes de confidentialité (`PrivacyInfo.xcprivacy`) de l'app et de l'extension Top Shelf : aucun suivi,
  aucune donnée collectée, raisons d'accès aux préférences et aux dates de fichiers du cache.
- Notes pour la revue de l'App Store dans `appstore/review-notes.md`.

### Changed
- Les mots de passe des fournisseurs et la clé TMDB passent dans le trousseau iCloud (chiffré de bout en bout,
  synchronisé entre appareils) au lieu des préférences et du stockage clé-valeur iCloud, où ils étaient en clair ;
  ceux déjà enregistrés y sont déplacés au premier lancement. Une version antérieure de l'app sur un autre appareil
  ne les voit plus : la mettre à jour. Sur un Mac sans trousseau synchronisé (build non signé), ils restent où ils
  étaient.
- Les journaux de lecture ne sont plus écrits que dans les builds de développement, et sans l'adresse complète du
  flux (qui contient l'identifiant et le mot de passe Xtream).

### Fixed
- Numéros de version : les apps et l'extension Top Shelf portaient toujours 1.0 (1) au lieu de `MARKETING_VERSION`
  et du numéro de build du workflow, ce qui faisait refuser par App Store Connect tout envoi après le premier.
- Mac App Store : catégorie de l'app (`LSApplicationCategoryType`, Divertissement) exigée à l'envoi.
- Envois à App Store Connect : `ITSAppUsesNonExemptEncryption` à non (HTTPS et DNS chiffré seulement), plus de
  question de conformité à l'exportation à chaque build.
- Réseau local : texte d'autorisation (`NSLocalNetworkUsageDescription`, traduit) pour les portails et proxys du
  réseau local, sans lequel le système les bloquait sans le dire.
- Traductions de l'avatar d'un fournisseur (couleurs, style) relues : elles étaient traduites automatiquement.

## 1.9.1

### Fixed
- Noms de listes : Réglages › Filtres › Nettoyer les noms de listes › « Retirer les symboles et les espaces en
  trop » (activé par défaut, synchronisé par iCloud) retire les ★, emojis et | comme avant, et maintenant aussi
  les espaces doublés ou en début et fin de nom quels qu'ils soient (tabulations, espaces insécables, retours à la
  ligne) et les caractères invisibles (espace sans largeur, BOM). Désactivé, les noms restent tels que le
  fournisseur les envoie, sauf si un texte à retirer est ajouté.

## 1.9.0

### Added
- Langues audio et sous-titres : Réglages › Langues choisit la langue audio et celle des sous-titres (désactivés
  par défaut) prises au lancement d'une vidéo quand le flux en propose plusieurs, avec le lecteur système comme
  avec VLC. Pendant la lecture, le menu « Audio et sous-titres » change de piste : menu du lecteur système,
  bouton dans les commandes du lecteur VLC (iPhone, iPad, Mac) et dans les commandes de l'iPhone Duo plié ; sur
  Apple TV avec VLC, en maintenant la touche centrale de la télécommande. Une piste choisie pendant la lecture
  devient la langue des vidéos suivantes (et s'affiche dans les Réglages). Sous-titres désactivés, aucun ne
  s'affiche, même ceux que le flux active par défaut (sauf les sous-titres forcés dans la langue de l'audio, avec
  le lecteur système), sauf si les réglages d'accessibilité de l'appareil demandent des sous-titres partout.

### Fixed
- Apple TV, Réglages : les sélecteurs (synchro audio, langues audio et sous-titres, durée du cache, taille
  maximale, guide de secours, DNS…) ne sont plus des barres segmentées aux libellés tronqués mais des lignes qui
  affichent la valeur choisie et ouvrent un menu des autres. Le bouton « Vider le cache » n'est plus
  rouge sur le fond clair du focus, illisible.
- Lecteur VLC (iPhone, iPad, Mac) : les commandes restent 15 secondes quand un menu (synchro audio, audio et
  sous-titres) s'ouvre au lieu de se masquer en le fermant ; après un choix, elles se masquent comme d'habitude.
- Apple TV : le bandeau « Reprendre » du Top Shelf est partagé dans un fichier du groupe d'apps plutôt que dans
  ses préférences partagées, que tvOS signalait à chaque accès (« Couldn't read values in CFPrefsPlistSource »).

## 1.8.0

### Added
- Apple TV : quand l'icône d'IPTV est sélectionnée sur l'écran d'accueil, le bandeau du haut (Top Shelf) affiche
  la rangée « Reprendre » du fournisseur sélectionné (affiches, épisode en cours, barre de progression). Un clic
  ouvre la fiche du titre, la touche lecture le reprend là où il en était ; un titre d'un autre fournisseur bascule
  d'abord sur ce fournisseur (la fiche s'ouvre une fois ses listes chargées). Sans rien en cours, l'image fixe du
  bandeau reste affichée. Les affiches sont copiées en taille réduite ; pendant la lecture, la progression du
  bandeau se met à jour au plus une fois par minute.

## 1.7.0

### Added
- Fiches films et séries : rangée « Bandes-annonces et vidéos » (TMDB, bandes-annonces en premier, dans la
  langue de l'app d'abord ; YouTube ou Vimeo, l'app YouTube sur Apple TV) et rangée « Casting » (photos, rôles),
  avec la réalisation ou la création et la musique. Clé TMDB nécessaire ; sans clé, le casting des séries vient
  de TVmaze.
- Direct : sur la fiche d'une chaîne et dans le panneau de l'écran Direct, le programme en cours avec son
  résumé, son affiche, ses bandes-annonces et son casting (film ou série de ce titre exact sur TMDB ; casting
  TVmaze sans clé). Dans le lecteur, l'affiche du programme en cours remplace le logo de la chaîne.
- Cache local des réponses TMDB, TVmaze et iTunes (une semaine) : taille maximale réglable, taille utilisée et
  bouton pour le vider dans Réglages › Cache des métadonnées.

### Fixed
- Réglages iCloud (DNS chiffré, clé TMDB, guide de secours) : un appareil qui n'avait pas encore reçu un
  changement ne renvoie plus son ancienne valeur par-dessus ; seuls les réglages changés sur l'appareil partent
  vers iCloud, et un DNS changé ailleurs s'applique tout de suite.
- Direct : plantage en passant vite d'une chaîne à l'autre (aperçu de l'écran Direct, zapping dans le lecteur).
  Le lecteur VLC d'une chaîne quittée est gardé jusqu'à son arrêt complet au lieu d'être libéré en plein arrêt,
  le lecteur n'en crée plus un à chaque rafraîchissement de l'écran, et des zaps rapides finissent sur la
  dernière chaîne demandée.

## 1.6.3

### Removed
- Logs de diagnostic temporaires : la requête `get_series_info` (avec les identifiants Xtream) et le suivi du
  bouton « Épisode suivant ».

## 1.6.2

### Added
- Apple TV, direct : balayer vers le haut ou le bas ouvre la liste des chaînes, où l'on se déplace en
  balayant ; un clic haut ou bas change de chaîne.
- Direct (iPad, Mac, Apple TV, iPhone Duo) : la chaîne sélectionnée joue en aperçu muet à la place de son logo
  dans le panneau de droite ; il s'arrête pendant la lecture en plein écran (une seule connexion), un toucher
  ouvre le lecteur.
- Lecteur VLC : glisser la tête de lecture (barre sur iPhone et iPad, iPhone Duo compris ; balayage de la
  télécommande sur Apple TV quand la lecture est en pause) ne déplace que l'indicateur, la lecture s'y place
  quand on arrête de bouger.
- Séries : bouton discret « Épisode suivant » en bas à droite 30 s avant la fin, et passage automatique à
  l'épisode suivant à la fin (premier épisode de la saison suivante après le dernier d'une saison) ; les 30
  dernières secondes comptent comme vu. Sur Apple TV : flèche bas avec VLC ; avec le lecteur système, l'annonce seule et l'enchaînement à la fin.
- Lecteur : le résumé du film ou de l'épisode s'affiche avec les commandes ; sur iPhone Duo plié, le panneau
  montre la jaquette, le programme en cours (direct), l'épisode ou le résumé comme les autres lecteurs.
- Séries : titres et résumés d'épisodes manquants complétés depuis TMDB (clé facultative dans Réglages › Détails
  des épisodes, dans la langue de l'app), puis l'iTunes Store (FR) et TVmaze, sans clé ; gardés une semaine.
- Réglages synchronisés via iCloud : clé TMDB, DNS chiffré et guide de secours (le décalage audio reste propre à
  chaque appareil).
- Stalker : mêmes titres et résumés d'épisodes que Xtream (descriptions de la série ou de la saison recopiées
  dans les épisodes retirées, titres complétés).
- Guide de secours : un guide XMLTV public (xmltvfr.fr, « Complet » par défaut, ou France, TNT, une adresse
  personnalisée, ou désactivé dans Réglages › Guide de secours) comble ce que les guides du fournisseur omettent,
  dont le programme en cours qu'il ne liste plus. Téléchargé compressé une fois par 12 h, lu en flux, chaînes
  associées par identifiant de guide ou par nom (par nom seulement pour les chaînes francophones ou sans préfixe
  de pays) ; il ne remplace jamais les programmes du fournisseur, et un programme qui déborde sur le suivant du
  fournisseur est coupé à son début au lieu d'être écarté (il s'affiche alors aussi dans le lecteur)
- Écran de chargement (logo, fournisseur, progression) au lancement et au changement de fournisseur, tant que
  ses listes ne sont pas affichées : l'app ne semble plus bloquée pendant ce temps. Avec des listes en cache,
  il disparaît dès qu'elles s'affichent, la mise à jour continuant en arrière-plan. Au bout de 6 s, il propose de
  passer à un autre fournisseur ou de continuer sans attendre

### Fixed
- Apple TV : toutes les chaînes en direct passent par VLC, comme sur iPhone et iPad ; le lecteur système en
  jouait certaines (dont les 4K) sans l'image.
- Films, séries et recherche : « Tout » n'affiche plus ce que contiennent les listes masquées par leur langue
  (« EN | Films » avec l'anglais masqué), même quand le titre porte une autre étiquette (« MULTi »).
- Reprise des séries via iCloud : la progression n'emporte plus le résumé de la série dans chaque épisode et
  reste sous un plafond de taille, pour ne plus dépasser le quota iCloud (au-delà, plus rien n'était synchronisé).
- Séries (Xtream) : les épisodes n'affichent plus un résumé recopié par le panel (celui de la série, celui de la
  saison, ou un même texte partagé par plusieurs épisodes) ; le vrai résumé est cherché dans `plot`, `overview`
  ou `description`
- Séries (Xtream) : le titre de l'épisode est pris dans `info.name` / `info.title`, sinon après son numéro dans
  `title` (« Lost in Space S03E01 (MULTi) - Three Little Birds » → « Three Little Birds », sans les étiquettes
  MULTi, VOSTFR, 1080p…) ; « Épisode 3 » quand le panel n'en donne pas
- Xtream : les valeurs bouche-trou des panels ne s'affichent plus (résumé « n/A », « - »…, image
  `not-found.jpg`) : ni comme résumé ni comme visuel des films, séries et épisodes
- DNS chiffré avec VLC : les flux ne sont lus par adresse IP que si le DNS du réseau ne trouve pas le serveur ou
  répond d'autres adresses ; les panels derrière un CDN ou un reverse proxy (qui ont besoin du nom) restent lisibles
- Synchro audio : la session audio est prête avant que VLC ouvre sa sortie, pour que la latence Bluetooth / AirPlay
  soit bien compensée dès le départ
- Liste des chaînes : une ligne sortie puis revenue pendant qu'elle attendait son tour redemande bien son guide
- Programmes en double ou mal placés (TF1…) quand le guide mêle des sources aux horaires décalés : deux
  programmes qui se chevauchent sur plus de la moitié du plus court ne font qu'un (le plus long est gardé), et
  « Ensuite » ne liste que ce qui commence après la fin du programme en cours
- Programme en cours absent quand le fournisseur ne le liste plus (constaté : son guide court et son XMLTV ne
  donnent que les programmes commencés depuis moins d'une demi-heure, TF1, M6, ARTE…) :
  - un programme déjà connu et toujours en cours est gardé quand le guide est redemandé
  - sinon la ligne de la chaîne affiche le suivant (« Ensuite 00:35 · … ») au lieu de la catégorie
  - le guide court du fournisseur l'emporte sur l'XMLTV quand ils se contredisent (M6, TMC)
  - Xtream : le guide du jour n'est plus redemandé quand le panel ne le sert pas
- Fiche de la chaîne (Live TV, détail) : elle lit le guide partagé et demande le guide court comme les lignes,
  au lieu d'une copie figée qui ignorait le guide court quand le guide complet n'avait pas le programme en cours

### Changed
- Versions minimales : iOS / iPadOS 18, tvOS 18, macOS 15 (au lieu de 17 / 17 / 14).
- Direct : la liste « Vus récemment » est retirée (et sa place libérée dans iCloud).
- Onglets : Direct passe après Films et Séries.
- Apple TV : les affiches de Films et Séries sont celles de l'Accueil (même taille, même focus), et partout la
  même taille (Tout afficher, recherche).
- Apple TV : l'onglet sélectionné s'affiche en violet quand le focus est ailleurs (Direct), au lieu du blanc.
- Nouvelle icône : une télé à antennes dont l'écran est une fenêtre sur une nuit étoilée (croissant de lune,
  collines), la lecture tracée par une constellation ; cadre blanc en clair, dégradé rose → cyan en sombre. Sur
  toutes les plateformes, l'écran de chargement et l'image Top Shelf.
- Icône iOS / iPadOS en mode sombre (écrans violets sur le fond sombre du système) et teinté, en plus du mode
  clair.
- Fond des écrans aux couleurs de l'icône : indigo très sombre avec deux lueurs violettes discrètes, pour que les
  textes restent lisibles.
- Accueil : Reprendre d'abord, puis Ma liste, le Top 10 des films et les listes de films choisies dans les
  réglages, puis le Top 10 des séries et leurs listes. « Tout voir » sur Reprendre et sur Ma liste
  ouvre tous leurs éléments (avec la progression pour Reprendre) ; sur Apple TV, une vignette « Tout afficher »
  en fin de rangée (les 6 premiers, puis la vignette). Pareil pour Reprendre et Ma liste dans Films et Séries. Le Top 10 prend les dix premiers titres du
  fournisseur quand il ne note pas assez de titres. Plus de titre mis en avant au-dessus (bandeau, ou fond qui
  suivait le focus sur Apple TV).
- Apple TV : l'onglet Recherche passe en dernier et n'affiche plus qu'une loupe ; le bouton des fournisseurs
  est aligné sur la barre d'onglets, avec son style (Liquid Glass sur tvOS 26).
- Direct : la première liste du fournisseur est sélectionnée en arrivant sur l'onglet (au lieu de « Toutes
  les chaînes »).
- Réglage DNS : texte orienté confidentialité / fiabilité, signale que les noms du réseau local ne sont plus
  trouvés ; l'adresse personnalisée s'applique une fois saisie, plus à chaque frappe
- Les journaux du lecteur VLC n'affichent plus l'URL du flux (identifiants Xtream), seulement le serveur

## 1.6.1

### Fixed
- Programme en cours parfois absent de la liste des chaînes :
  - une demande de guide court annulée (ligne sortie de l'écran en défilant) ou en échec bloquait la chaîne
    10 min comme si elle n'avait pas de guide ; elle est redemandée au prochain affichage (1 min après un échec)
  - les lignes affichées avant que le guide soit prêt (au lancement, au changement de fournisseur) le demandent
    dès qu'il l'est
  - à la fin du programme en cours, la ligne redemande la suite
  - Xtream et Stalker : beaucoup de portails donnent un guide court qui commence après le programme en cours ;
    il est alors complété par le guide du jour de la chaîne (`get_simple_data_table`), demandé seulement pour
    les chaînes qui ont un guide
  - les programmes sans durée d'un guide XMLTV, et les doublons de sources décalées de quelques minutes, ne
    masquent plus le vrai programme

### Changed
- Liste des chaînes plus fluide : les programmes fusionnés (guide complet + guide court) sont gardés par chaîne
  au lieu d'être recalculés à chaque affichage de ligne ; les guides courts attendent leur tour dans une file

## 1.6.0

### Added
- DNS chiffré (DNS sur HTTPS) au choix dans Réglages › Réseau : celui du réseau, Cloudflare, Quad9, Google ou
  une adresse personnalisée, pour les fournisseurs bloqués par le DNS du FAI. Il s'applique à toute l'app (listes,
  guide, lecteur système, HTTPS compris) ; avec VLC, les flux HTTP sont lus par adresse IP résolue par ce DNS

## 1.5.4

### Fixed
- Décalage son / image avec le lecteur VLC : la session audio est configurée pour la lecture vidéo, pour que VLC
  compense la latence de la sortie (AirPods, Bluetooth, AirPlay)

### Added
- Synchro audio réglable par pas de 50 ms (de −1 s à +1 s), gardée sur l'appareil : dans Réglages › Lecture sur
  toutes les plateformes, et dans un menu du lecteur sur iPhone, iPad et Mac

## 1.5.3

### Added
- Lecteur : logo de la chaîne, ou jaquette du film / de la série, à côté du titre et du programme (VLC sur iOS,
  macOS et Apple TV, lecteur système macOS) ; le lecteur système iOS / Apple TV la reçoit aussi dans ses
  métadonnées (panneau d'infos, À l'écoute)

### Fixed
- macOS : le lecteur système affiche la chaîne, le programme en cours (horaires, progression, résumé) et le suivant
  avec les commandes, comme le lecteur VLC
- Programme en cours manquant quand le guide complet n'avait que les programmes suivants : le guide court de la
  chaîne complète désormais le guide complet au lieu d'être ignoré
- Programmes en double dans « Ensuite » (chaîne listée plusieurs fois dans le guide XMLTV)

## 1.5.2

### Changed
- Nouvelle icône (iOS, macOS, tvOS, Top Shelf) : écrans en verre dépoli empilés, lecture sur l'écran de devant,
  sur un dégradé indigo, violet et lavande
- Plus de rouge dans l'app : boutons, pastille DIRECT, progression et sélection passent au violet de l'icône ;
  abonnement expiré en orange ; la couleur « Rouge » des fournisseurs devient « Violet »

## 1.5.0

### Added
- Live TV : chaque chaîne affiche le programme en cours (titre, horaires, progression) à la place de sa catégorie,
  y compris quand le fournisseur n'a pas de guide complet : le guide court de la chaîne est alors demandé à
  l'affichage de la ligne (4 à la fois, redemandé toutes les 10 min ou à la fin du dernier programme connu)
- Lecteur : programme en cours avec horaires, barre de progression et résumé, puis le programme suivant ; mis à
  jour à chaque changement de chaîne et à la fin d'un programme
- Stalker : guide court par chaîne (`itv/get_short_epg`)

### Changed
- Xtream : les chaînes sont associées au guide XMLTV sans tenir compte de la casse ni des espaces
- Lecteur VLC : « DIRECT » en pastille rouge
- App et dépôt renommés IPTV (juju35/iptv) : projet Xcode `IPTV.xcodeproj`, archives de release
  `iptv-<version>-…zip`

## 1.4.0

### Added
- Mac : bouton plein écran dans le lecteur (en haut à droite, touche F), avec le lecteur système comme avec VLC

## 1.3.1

### Fixed
- Saisie de la recherche fluide (Apple TV, Live TV, Films, Séries) : la recherche attend une pause de 300 ms dans la
  frappe et tourne en arrière-plan, une recherche dépassée est abandonnée ; les catégories ne sont plus recalculées à
  chaque caractère ; sur Apple TV les noms sont préparés dès l'ouverture de l'onglet Rechercher

## 1.3.0

### Changed
- Recherche plus tolérante (Apple TV, Live TV, Films, Séries) : sans tenir compte des accents, de la ponctuation, des
  espaces ni de l'ordre des mots (« pokemon » trouve « Pokémon », « spider man » ou « spiderman » trouvent
  « Spider-Man », « lete » trouve « L'Été »)
- Meilleurs résultats en premier : titre exact, puis titres qui commencent par la recherche, puis mots qui commencent
  par elle ; sur Apple TV les 40 résultats affichés par rangée ne sont plus les 40 premiers du catalogue
- Apple TV : la recherche attend une courte pause dans la saisie et ne recalcule plus à chaque déplacement du focus ;
  plus d'« Aucun résultat » affiché pendant la frappe

## 1.2.1

### Fixed
- Apple TV : la fiche d'un film ou d'une série affiche de nouveau sa jaquette, nette, à droite du titre (l'arrière-plan
  flouté et assombri ne la laissait pas voir)

## 1.2.0

### Added
- Écran d'ajout du premier fournisseur : bouton « Recharger depuis iCloud » pour récupérer les fournisseurs
  enregistrés sur les autres appareils quand la première synchronisation iCloud n'a rien ramené

## 1.1.2

### Fixed
- Première ouverture sur un nouvel appareil (Apple TV…) : l'app attend les fournisseurs enregistrés dans iCloud
  (« Recherche de vos fournisseurs dans iCloud… », 15 s au plus) au lieu de proposer tout de suite d'en ajouter un
- Un fournisseur ajouté avant l'arrivée des fournisseurs iCloud ne les remplace plus sur les autres appareils : les
  deux listes sont fusionnées

## 1.1.1

### Fixed
- iOS : le clavier se masque sur tous les écrans (clavier scindé de l'iPhone Duo, clavier flottant de l'iPad) — toucher
  hors du champ, faire défiler, touche Rechercher ou bouton au-dessus du clavier
- iPhone : le champ de recherche de Live TV s'affiche de nouveau (un espace vide le remplaçait) ; les catégories
  défilent avec les chaînes

## 1.1.0

### Changed
- Accueil : bannière plein écran sous la barre de navigation (Lecture, Ma liste, Plus d'infos),
  titre mis en avant tiré au hasard, rangées d'affiches sans légende, Top 10 films et séries (note du
  fournisseur) avec grands chiffres, « Tout afficher » sur chaque rangée, squelette animé pendant le chargement
- Apple TV : billboard au-dessus des rangées qui suit l'affiche sous le focus (artwork, titre, infos, résumé)
- Fiche détail iPhone, iPad et Mac : artwork bord à bord, titre et ligne d'infos, bouton Lecture blanc pleine
  largeur, Reprendre au début en gris, action Ma liste ; la Lecture de la bannière démarre directement
- Favoris des films et séries renommés « Ma liste » (+ / ✓), les chaînes gardent leurs favoris
- Fluidité : rangées de l'accueil calculées une fois par catalogue (plus à chaque rafraîchissement), artwork de
  la bannière et de la fiche en cache (affiche de la rangée affichée tout de suite), affiches qui réagissent
  au toucher et au survol

### Fixed
- iPhone Duo en paysage : le sélecteur de fournisseur passe juste au-dessus de la barre d'onglets latérale ; sous
  les icônes réseau, la Dynamic Island le recouvrait

## 1.0.0

### New
- Client IPTV pour iPhone (iPhone Duo compris), iPad, Mac et Apple TV, en SwiftUI, à l'interface de plateforme de streaming :
  accueil avec bannière et carrousels par catégorie, onglets Live TV, Films et Séries avec grille, filtre par
  catégorie et recherche
- Fournisseurs Xtream Codes (identifiant / mot de passe) et Stalker / Ministra (adresse MAC), plusieurs comptes,
  test de connexion, synchronisés entre appareils via iCloud
- Fiche détail : affiche, résumé, note, guide des programmes pour les chaînes en direct (Xtream)
- Séries : sélecteur de saison et liste des épisodes de la saison, avec vignettes et résumés
- Lecture avec le lecteur système (HLS, MP4, AirPlay) et bascule automatique sur VLC pour les autres formats
  (MKV, AVI, MPEG-TS…)
- iPhone Duo à moitié plié : vidéo d'un côté du pli et commandes de l'autre (posture ordinateur ou livre)
- Icône pour iOS, macOS et Apple TV (icône à couches et images top shelf)
