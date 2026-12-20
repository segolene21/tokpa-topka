# Tokpa-Tokpa · Application chauffeur

Application Flutter utilisée par le chauffeur d'un bus. Elle envoie la position GPS du bus à l'API toutes les 2 secondes. L'appli client affiche alors le bus en direct sur la carte et calcule le temps d'attente aux arrêts.

## Fonctionnement

1. Le chauffeur choisit sa **ligne** (liste récupérée depuis `GET /lignes`).
2. Il choisit son **bus** (immatriculation).
3. Il indique son **sens** : vers le terminus ou vers le départ de la ligne.
4. Il appuie sur **Démarrer le service** : l'appli demande l'accès au GPS, puis envoie la position avec `POST /bus/{id}/position`.
5. L'écran affiche l'état de l'envoi (vert = position envoyée), l'heure du dernier envoi, le nombre d'envois, la vitesse et la position.
6. Le bouton **Arrêter le service** coupe les envois.

Données envoyées à l'API : `lat`, `lng`, `vitesse` (m/s) et `sens` (`aller` ou `retour`).

## Lancer l'appli

Prérequis : Flutter installé, et l'API lancée (voir le README du dossier `backend`).

    cd chauffeur
    flutter pub get
    flutter run -d chrome

L'adresse de l'API se modifie directement dans l'appli, dans le champ « Serveur » (par défaut `http://127.0.0.1:8000`). Sur un vrai téléphone, utiliser l'adresse IP du PC et lancer l'API avec `uvicorn app.main:app --host 0.0.0.0`.

## Limites actuelles

- La liste des bus est écrite dans le code (`tousLesBus` dans `lib/main.dart`), car l'API ne propose pas de route pour la lister.
- L'API n'a pas de route « fin de service » : un bus arrêté reste visible jusqu'à l'expiration de sa dernière position.