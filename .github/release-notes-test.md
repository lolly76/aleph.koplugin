**Version de test, pas une version stable.** Aleph 1.3.0 avec la synchro Grimmory (fork lolly76), version 1.3.0-grimmory.5.

## Installer

1. Télécharge `aleph.koplugin.zip` ci-dessous et décompresse-le.
2. Copie le dossier `aleph.koplugin` dans `koreader/plugins/` sur la liseuse (remplace l'ancien s'il existe).
3. Redémarre KOReader.

Sans compte Grimmory, Aleph fonctionne comme avant : rien ne part sur le réseau.

## Brancher Grimmory

1. Dans Aleph : **Réglages > Bibliothèque > Grimmory**, mets l'adresse du serveur (par exemple `http://192.168.1.10:6060`).
2. **Compte Grimmory** : ton identifiant et ton mot de passe du site Grimmory. Aleph crée l'utilisateur KOReader et active la synchro de la progression tout seul.
3. **Synchroniser avec Grimmory maintenant** pour faire correspondre les livres.

## Nouveau depuis la préversion précédente (grimmory.4)

- Un serveur injoignable (Wi‑Fi coupé, serveur resté à la maison) ne fait plus rien perdre : positions, statuts et sessions attendent le retour du serveur.
- Après des semaines sans serveur, tout part par petits lots au lieu de rester bloqué.
- Grosses bibliothèques : la correspondance des livres se fait en arrière-plan, sans figer l'accueil, et marche au-delà de 13 000 livres.
- Statut et étoiles changés depuis les écrans de KOReader (appui long dans le gestionnaire de fichiers, Informations sur le livre) partent aussi vers Grimmory.
- Connexion à un compte sans la permission « KOReader Sync » : Aleph le dit au lieu de rester muet.

## À vérifier

- La progression passe d'un appareil à l'autre (ouvrir un livre propose d'aller plus loin).
- « En pause » et « Terminé » restent tels quels dans Grimmory après une fermeture du livre.
- Les surlignages d'un EPUB apparaissent dans le lecteur web de Grimmory, et inversement, sans ralentir la liseuse.
- Parcourir Grimmory et télécharger un livre.
- Toujours connecté après plus de 2 heures.
- Couper le Wi‑Fi pendant une synchro, ou lire loin du serveur : rien ne se perd au retour.
- Changer le statut d'un livre par un appui long dans le gestionnaire de fichiers : il arrive dans Grimmory.

## En cas de problème

Envoie le fichier `koreader/crash.log` (les lignes « Aleph ») avec ce que tu faisais.
