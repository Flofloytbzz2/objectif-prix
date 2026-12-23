# ObjectifPrix pour Android

Application Android native en Kotlin et Jetpack Compose, construite avec la même identité visuelle sombre, les accents menthe/violet et le même compte Supabase que la version iOS.

## Fonctions de cette première version

- Connexion Supabase avec Google et Discord via OAuth PKCE.
- Session et jeton de renouvellement conservés sur l'appareil.
- Synchronisation des objectifs avec la table `public.goal_records`.
- Création locale d'objectifs et suppression synchronisée (suppression logique).
- Conservation des champs d'historique et des mouvements d'épargne reçus du cloud.

## Configuration

Le projet utilise le même projet Supabase que les versions iOS et Linux. La clé intégrée est la clé publique `sb_publishable`, jamais une clé `service_role`.

Dans Supabase, l'URL de retour suivante doit être autorisée dans **Authentication → URL Configuration → Redirect URLs** :

```text
objectifprix://auth-callback
```

Google et Discord doivent être activés dans **Authentication → Providers**. Les identifiants OAuth restent configurés côté Supabase.

La table `public.goal_records` doit avoir été créée avec le script `supabase/schema.sql`.

## Compiler

Depuis le dépôt :

```bash
gradle -p android :app:assembleDebug
```

L'APK de test est généré dans :

```text
android/app/build/outputs/apk/debug/app-debug.apk
```

Le workflow GitHub Actions **Construire ObjectifPrix Android** produit aussi cet APK comme artefact.

## État du portage

Ceci est le premier socle Android : authentification, compte, liste d'objectifs et synchronisation de base. La parité complète avec iOS reste à réaliser et à tester : relevé automatique des prix, historique graphique, opérations d'épargne, notifications, paramètres et import de sauvegardes.
