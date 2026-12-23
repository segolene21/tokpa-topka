# Tokpa-Tokpa · Application chauffeur

Application Flutter utilisée par le chauffeur d'un bus. Elle envoie la position GPS du bus à l'API toutes les 2 secondes. L'appli client affiche alors le bus en direct sur la carte et calcule le temps d'attente aux arrêts.

Elle a le même style que l'appli client : logo, icône, couleurs (vert Tokpa-Tokpa, bandeau bleu nuit à la connexion) et pastilles de ligne.

## Fonctionnement

1. Le chauffeur se **connecte** avec l'identifiant et le code personnel donnés par l'exploitant (`POST /chauffeurs/connexion`). L'API lui remet un jeton.
2. Il choisit sa **ligne** (liste récupérée depuis `GET /lignes`).
3. Il choisit son **bus** (liste récupérée depuis `GET /flotte`).
4. Il indique son **sens** : vers le terminus ou vers le départ de la ligne.
5. Il appuie sur **Démarrer le service** : l'appli demande l'accès au GPS, puis envoie la position avec `POST /bus/{id}/position`, accompagnée du jeton.
6. L'écran affiche l'état de l'envoi (vert = position envoyée), l'heure du dernier envoi, le nombre d'envois, la vitesse et la position.
7. Le bouton **Arrêter le service** coupe les envois. Le bouton de déconnexion, en haut à droite, ramène à l'écran de connexion.

Si l'API redémarre, le jeton n'est plus valable : l'appli arrête le service et propose de se reconnecter.

Données envoyées à l'API : `lat`, `lng`, `vitesse` (m/s) et `sens` (`aller` ou `retour`).

## Lancer l'appli

Prérequis : Flutter installé, et l'API lancée (voir le README du dossier `backend`).

    cd chauffeur
    flutter pub get
    flutter run -d chrome

L'adresse de l'API se modifie sur l'écran de connexion, dans la rubrique « Serveur » (par défaut `http://127.0.0.1:8000`). Les comptes de démonstration sont listés dans le README du dossier `backend`. Sur un vrai téléphone, utiliser l'adresse IP du PC et lancer l'API avec `uvicorn app.main:app --host 0.0.0.0`.

## Limites actuelles

- L'appli doit rester ouverte à l'écran pendant le service : si le téléphone se verrouille ou si le chauffeur change d'appli, les envois s'arrêtent.
- L'API n'a pas de route « fin de service » : un bus arrêté reste visible jusqu'à l'expiration de sa dernière position.