**Version de test, pas une version stable.** Aleph 1.3.0 avec la synchro Grimmory (fork lolly76), version 1.3.0-grimmory.6.

## Installer

1. Télécharge `aleph.koplugin.zip` ci-dessous et décompresse-le.
2. Copie le dossier `aleph.koplugin` dans `koreader/plugins/` sur la liseuse (remplace l'ancien s'il existe).
3. Redémarre KOReader.

Sans compte Grimmory, Aleph fonctionne comme avant : rien ne part sur le réseau.

## Brancher Grimmory

1. Dans Aleph : **Réglages > Bibliothèque > Grimmory**, mets l'adresse du serveur (par exemple `http://192.168.1.10:6060`).
2. **Compte Grimmory** : ton identifiant et ton mot de passe du site Grimmory. Aleph crée l'utilisateur KOReader et active la synchro de la progression tout seul.
3. **Synchroniser avec Grimmory maintenant** pour faire correspondre les livres.

## Nouveau depuis la préversion précédente (grimmory.5)

- La position part aussi à la mise en veille et quand le Wi‑Fi se coupe, et Aleph redemande celle de Grimmory au réveil et au retour du Wi‑Fi.
- Une position plus avancée dans Grimmory, venue d'un autre appareil, n'est plus écrasée par un livre ouvert hors ligne ou par une copie neuve : Aleph propose d'y aller, et « Rester ici » envoie la tienne.
- Changer la mise en page (KOReader recharge le livre) ne repose plus la question.
- Un livre dont le fichier diffère de celui du serveur, mais reconnu par ton compte, synchronise quand même sa progression.
- Écrans couleur Kaleido (Kobo Libra Colour, Clara Colour…) : l'accueil, la bibliothèque, les fiches et les menus s'affichent avec les vraies couleurs, sans traces de l'écran précédent.

## À vérifier

- La progression passe d'un appareil à l'autre (ouvrir un livre ou réveiller la liseuse propose d'aller plus loin).
- Ouvrir un livre hors ligne, tourner une page, le fermer : la position plus avancée de Grimmory reste.
- Sur Kobo Libra Colour, avec un thème en couleurs ou en teintes : l'accueil et les fiches se rafraîchissent proprement.
- « En pause » et « Terminé » restent tels quels dans Grimmory après une fermeture du livre.
- Les surlignages d'un EPUB apparaissent dans le lecteur web de Grimmory, et inversement, sans ralentir la liseuse.
- Parcourir Grimmory et télécharger un livre.
- Toujours connecté après plus de 2 heures.
- Couper le Wi‑Fi pendant une synchro, ou lire loin du serveur : rien ne se perd au retour.
- Changer le statut d'un livre par un appui long dans le gestionnaire de fichiers : il arrive dans Grimmory.

## En cas de problème

Envoie le fichier `koreader/crash.log` (les lignes « Aleph ») avec ce que tu faisais.
