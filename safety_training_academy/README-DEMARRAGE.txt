SAFETY TRAINING ACADEMY — VERSION FRONT-END DE DÉMONSTRATION

CONTENU
- index.html : accueil
- apropos.html : présentation, méthodologie, historique et agréments
- formations.html : catalogue avec catégories et liens de cours
- cours.html : écran d'accès aux cours et quiz exemple
- inscription.html : formulaire et simulation de demande de paiement
- connexion.html : espace étudiant (interface)
- certifications.html : règles d'accès aux certificats
- interactions.html : questions/réponses (simulation locale)
- admin.html : maquette de paramètres et gestion pédagogique
- css/style.css : palette orange, bleu nuit et gris, responsive
- js/app.js : interactions de démonstration
- assets/ : emplacement des logos, images et médias

OUVRIR EN LOCAL
Décompressez le ZIP puis ouvrez index.html dans un navigateur.

PUBLIER SUR NETLIFY
1. Connectez-vous à Netlify.
2. Dans l'espace de déploiement manuel, glissez-déposez le dossier du site décompressé (ou le ZIP selon l'interface proposée).
3. Netlify génère une adresse temporaire en .netlify.app.
4. Pour un domaine personnalisé : Site configuration / Domain management / Add a domain. Vous pouvez acheter un domaine directement dans Netlify si l'extension souhaitée est disponible, ou acheter ailleurs puis le connecter.

LOGO
Déposez votre logo dans assets/logo-safety.png. Ouvrez assets/README.txt pour le remplacement du logo temporaire dans les pages HTML.

LIMITES IMPORTANTES — À LIRE AVANT TOUTE MISE EN SERVICE
Cette livraison est un prototype front-end statique. Elle ne constitue PAS une plateforme de paiement ou de formation sécurisée en production.
- Les formulaires et interactions utilisent localStorage sur le navigateur de démonstration. Aucun courriel n'est envoyé, aucun paiement n'est encaissé et les données ne sont pas partagées entre appareils.
- Le paiement Orange Money, MTN MoMo, Wave, Moov Money, M-Pesa, virement bancaire ou carte exige des comptes marchands, une passerelle de paiement/API, des clés secrètes conservées côté serveur et des webhooks de confirmation. Ne jamais mettre de clés ou mots de passe dans le JavaScript public.
- Le workflow succursale exige un backend : création de facture, notification à la secrétaire, enregistrement de sa décision et confirmation vérifiable du paiement. Ne pas accepter une simple réponse navigateur comme preuve de paiement.
- L'authentification, la base de données, la gestion des rôles, les cours privés, l'examen noté, le seuil caché de 16/20, la validation pratique, les certificats PDF vérifiables et les courriels transactionnels doivent être implémentés côté serveur. Un site statique seul ne peut pas protéger le seuil d'examen ni verrouiller réellement les certificats.
- Netlify peut héberger le front-end. Pour les fonctions serveur, utiliser par exemple Netlify Functions avec une base de données externe et un fournisseur d'authentification/paiement adapté aux pays ciblés.
- Google Translate est un outil tiers ; son widget peut être ajouté selon les conditions et la disponibilité de Google. La présente version contient les pages en français, mais n'intègre pas encore le widget Google Translate.
- Avant publication commerciale, ajouter politique de confidentialité, conditions de vente, règles de remboursement, coordonnées officielles, mentions légales et preuves des agréments réellement détenus.

ADMINISTRATEUR
admin.html est une maquette non protégée. Ne pas la présenter comme un véritable panneau admin public. Le seuil 16/20 est montré uniquement dans cette maquette d'administration; en production, il doit être stocké côté serveur et jamais transmis au navigateur étudiant.


BASE DE DONNÉES AJOUTÉE
Le dossier database/ contient le schéma PostgreSQL Supabase, les politiques de sécurité RLS et les étapes de configuration. Le schéma est un point de départ sécurisé, mais le site front-end n'est pas encore connecté à la base. Suivre database/CONFIGURATION-SUPABASE.txt. La clé service_role doit rester dans les variables secrètes Netlify côté serveur.
