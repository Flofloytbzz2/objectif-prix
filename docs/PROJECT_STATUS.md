# État du projet et feuille de route

Dernière mise à jour : 2026-12-23.

## État connu

- **iOS** : application SwiftUI présente dans `ObjectifPrix/`. Une branche de préparation de l’authentification Supabase existe : `feature/supabase-iphone-auth`. Les changements sont en attente de validation avant intégration.
- **Linux** : application Python présente dans `linux/`. Une refonte d’interface et un travail de diagnostic Supabase sont proposés dans la [PR #7](https://github.com/Flofloytbzz2/objectif-prix/pull/7). Cette PR est un travail en cours, pas une version intégrée à `main`.
- **Android** : APK disponible dans la [release Android](https://github.com/Flofloytbzz2/objectif-prix/releases/tag/android-latest). Le code source Android n’est pas clairement repéré dans l’arborescence actuelle.
- **Ancienne synchronisation** : Gist GitHub documenté dans `LISEZ-MOI.md`. À préserver jusqu’à ce que la migration soit testée.
- **Supabase** : projet backend configuré et fournisseurs Google/Discord paramétrés. L’intégration complète et la synchronisation des objectifs restent à vérifier plateforme par plateforme.

## Feuille de route

1. Stabiliser l’authentification iOS et tester Google/Discord sur appareil.
2. Finaliser l’interface Linux pour qu’elle reprenne les écrans et le fonctionnement iOS.
3. Mettre en place une couche de données Supabase commune : objectifs, montants, historique et suppressions.
4. Définir et vérifier les politiques RLS pour que chaque utilisateur n’accède qu’à ses propres données.
5. Migrer les données Gist/locales sans perte ; prévoir une sauvegarde et un retour arrière.
6. Identifier le code source Android et intégrer la même authentification/synchronisation.
7. Tester les scénarios multi-appareils : création, modification, suppression, hors ligne et conflits.
8. Retirer l’ancien système Gist uniquement après validation complète.

## Règles de travail

- Une branche par chantier : `feature/...`, `fix/...` ou `chore/...`.
- Ne pas développer directement sur `main`.
- Chaque changement doit être décrit dans une pull request.
- Laisser les PR de migration/refonte en brouillon tant que les tests ne sont pas terminés.
- Ne jamais supprimer des données ou secrets existants dans le cadre d’un simple rangement du dépôt.
