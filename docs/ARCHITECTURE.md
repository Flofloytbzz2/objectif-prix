# Architecture du projet

## Applications

### iOS
- Code : `ObjectifPrix/`
- Technologie : SwiftUI.
- Configuration de génération : `project.yml`.
- Compilation : `.github/workflows/build.yml`.

### Linux
- Code principal : `linux/objectif_prix.py`.
- Ancienne version autonome conservée à la racine : `objectif_prix_update.py`.
- Compilation AppImage : `.github/workflows/appimage.yml`.

### Android
- Une version APK est publiée dans la release [android-latest](https://github.com/Flofloytbzz2/objectif-prix/releases/tag/android-latest).
- Le code source Android correspondant n’est pas encore clairement identifié dans l’arborescence actuelle. Ne pas supposer que l’APK est généré par les workflows iOS/Linux.

## Données et synchronisation

### Système historique
La documentation utilisateur historique décrit une synchronisation par Gist GitHub. Elle doit être considérée comme un mécanisme de compatibilité tant que la migration n’a pas été vérifiée sur chaque plateforme.

### Cible Supabase
Supabase est prévu comme service central pour :
- authentifier les utilisateurs (Google et Discord déjà configurés côté fournisseur ; Apple reste à traiter) ;
- stocker les objectifs et leur historique ;
- synchroniser les mêmes données entre les applications.

La connexion à un fournisseur OAuth ne signifie pas automatiquement que les objectifs sont synchronisés. Il faut également valider le schéma de base, les politiques RLS, les opérations de lecture/écriture et la migration des données existantes.

## Règles de sécurité

- Ne jamais versionner de mot de passe, jeton privé, clé `service_role`, secret OAuth ou fichier de configuration personnel.
- Une clé publique/publishable peut être utilisée côté client selon les recommandations Supabase ; les accès aux données doivent être protégés par RLS.
- Conserver les données locales et les sauvegardes pendant la migration.
- Ne retirer le Gist qu’après vérification d’une migration complète et d’une restauration possible.
