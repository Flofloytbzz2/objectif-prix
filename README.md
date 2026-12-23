# Objectif Prix

Application de suivi des prix et de l’épargne, avec des versions iOS et Linux dans ce dépôt. Une version Android est également distribuée sous forme d’APK.

## Télécharger l’application

- **iPhone** : les builds de test sont disponibles dans [GitHub Actions – Construire l’IPA](.github/workflows/build.yml), sous forme d’artefacts. L’installation d’un IPA nécessite une signature et une méthode de distribution compatibles.
- **Linux** : [dernière AppImage](https://github.com/Flofloytbzz2/objectif-prix/releases/tag/pc-latest). Télécharge le fichier AppImage, rends-le exécutable puis lance-le.
- **Android** : [dernière version APK](https://github.com/Flofloytbzz2/objectif-prix/releases/tag/android-latest).

## Organisation du dépôt

| Chemin | Rôle |
| --- | --- |
| `ObjectifPrix/` | Application iOS en SwiftUI |
| `linux/` | Application Linux en Python |
| `.github/workflows/` | Compilation automatisée iOS et Linux |
| `docs/` | Architecture, état du projet et feuille de route |
| `project.yml` | Configuration XcodeGen du projet iOS |
| `LISEZ-MOI.md` | Guide utilisateur historique, notamment pour l’ancienne synchronisation |
| `objectif_prix_update.py` | Ancienne version Linux autonome, conservée pour compatibilité |
| `ObjectifPrixiOS.zip` | Archive historique de la version iOS |

## Fonctionnalités principales

- Création et suivi de plusieurs objectifs d’achat.
- Suivi des prix et de la progression de l’épargne.
- Historique et outils de gestion propres aux versions.

## Synchronisation et comptes

La synchronisation historique repose sur un **Gist privé GitHub**. La migration vers **Supabase** (connexion Google/Discord et synchronisation cloud commune) est en cours de préparation dans des branches et pull requests séparées.

**Important :** la connexion OAuth et la synchronisation des objectifs sont deux étapes différentes. Tant que les changements Supabase ne sont pas validés et intégrés, ne considère pas la synchronisation cloud comme active sur toutes les versions. Ne supprime pas les anciennes sauvegardes ni le mécanisme Gist avant validation de la migration.

Voir [l’état du projet](docs/PROJECT_STATUS.md) et [l’architecture cible](docs/ARCHITECTURE.md).

## Compilation

- Linux : [workflow AppImage](.github/workflows/appimage.yml).
- iOS : [workflow de compilation IPA](.github/workflows/build.yml).

Les workflows peuvent être lancés depuis l’onglet **Actions** de GitHub. Les artefacts de compilation ne garantissent pas à eux seuls qu’une application est signée et installable sur un appareil.

## Contribuer / modifier

Travaille dans une branche dédiée, vérifie le build concerné, puis ouvre une pull request vers `main`. Évite de fusionner directement les travaux de migration ou de refonte sans test sur les appareils concernés.
