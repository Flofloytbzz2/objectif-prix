# Configuration Supabase d'ObjectifPrix

Cette configuration permet à ObjectifPrix iOS et Linux de partager les objectifs dans le même compte.

## 1. Créer la table et activer la sécurité

Dans le tableau de bord Supabase, ouvre **SQL Editor**, colle le contenu de `schema.sql`, puis exécute-le.

La table `public.goal_records` stocke une ligne par objectif et par utilisateur. Les règles RLS limitent chaque utilisateur à ses propres lignes grâce à `auth.uid() = user_id`.

## 2. Vérifier les fournisseurs OAuth

Dans **Authentication → Providers**, active uniquement les fournisseurs que tu souhaites proposer dans ObjectifPrix :
- Google
- Discord

Les identifiants OAuth restent configurés côté Supabase. Ne place jamais un secret OAuth ni la clé `service_role` dans l'application ou dans GitHub.

## 3. Ajouter les URL de retour

Dans **Authentication → URL Configuration → Redirect URLs**, ajoute :

```text
objectifprix://auth-callback
http://127.0.0.1:8765/auth/callback
```

La première adresse est utilisée par iOS, la seconde par Linux. Le client Linux utilise un retour local sur la machine, pas un serveur public.

## 4. Première synchronisation

1. Installe la version de test sur iPhone et Linux.
2. Pour le premier test, connecte les deux appareils avec le même fournisseur (Google sur les deux, ou Discord sur les deux).
3. Vérifie que les objectifs apparaissent sur les deux appareils.
4. Si tu utilises encore l'ancien Gist GitHub, lance explicitement **Importer mes anciennes données GitHub** depuis l'écran Compte. L'importation lit l'ancien Gist et copie les objectifs vers Supabase sans le supprimer.

Ne supprime pas l'ancien Gist avant d'avoir vérifié les objectifs et leur historique sur les deux appareils.
